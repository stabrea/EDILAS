extends Control
## The Wayglass reflects the current world. Its buttons open existing pages.
## No clock, inventory, network or saved preference is owned by this overlay.
signal action(id: String)
signal dismissed

const State = preload("res://core/state.gd")
const Touch = preload("res://ui/touch.gd")
const Vitals = preload("res://ui/vitals.gd")
const Icons = preload("res://icons/icons.gd")
const DISPLAY: Font = preload("res://fonts/Cinzel.ttf")
const GOLD := Color("#ffda8b")
const PEARL := Color("#fff4da")
const BLUE := Color("#93e2d9")
const INK := Color("#061722")
# Text, atlas key, command, enamel tint, and accessible purpose.
const APPS := [
	["Crossings","waystone","go:expedition:routes","78e5da","Explore other lands and cities"],
	["Academy","arcane","go:school:campus","b6a3f7","Find teachers and training"],
	["Family","heart","go:family:home","f697a7","Visit your family"],
	["Stable","coop","go:stable:yard","efba7f","Look after your animals"],
	["Prayer","rune","go:covenant:record","ffe391","Visit the shrine"],
	["Spells","wand","go:mark:lessons","9cbbff","Study magic"],
	["Research","tonic","go:science:desk","a6db9f","Review discoveries"],
	["Guide","book","go:root:guide","dcb283","Learn how to play"],
	["Town","town","go:social:town","ffc488","Check your community"],
	["Journal","journal","go:story:journal","efab94","Continue your story"],
	["Pack","bag","go:craft:bag","ffdc83","Inspect or equip items"],
	["Map","map","do:map","94e2c7","Open the world map"]
]

var rows: Array[Button] = []
var back := Button.new()
var scroll := ScrollContainer.new()
var frame := Rect2()
var clock_text := ""
var weather_text := ""
var _day := 1
var _minute := 480
var _weather := "clear"
var _factor := 1.0
var _touch := false
var _pad := false
var _target := 48.0
var _art := Icons.new()
var _calendar: Vitals
var _tray := Control.new()
var _sky := Rect2()
var _banner := Rect2()
var _screen := Rect2()
var _columns := 4
var _points := 16
var _focus := 0
var _last_record := 0
var _horizon := GradientTexture2D.new()
var _halo := GradientTexture2D.new()
var _glass := GradientTexture2D.new()

func _init() -> void:
	hide()
	mouse_filter = MOUSE_FILTER_STOP

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_layout)
	_calendar = Vitals.new(get_theme_default_font(),_art)
	_horizon.width = 8
	_horizon.height = 128
	_horizon.fill_to = Vector2.DOWN
	_horizon.gradient = Gradient.new()
	_horizon.gradient.offsets = PackedFloat32Array([0,0.52,1])
	_halo.width = 128
	_halo.height = 128
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5,0.5)
	_halo.fill_to = Vector2(1.0,0.5)
	_halo.gradient = Gradient.new()
	_halo.gradient.offsets = PackedFloat32Array([0,0.27,1])
	_halo.gradient.colors = PackedColorArray([Color.WHITE,Color("#ffffff70"),Color("#ffffff00")])
	_glass.width = 128
	_glass.height = 8
	_glass.fill_to = Vector2.RIGHT
	_glass.gradient = Gradient.new()
	_glass.gradient.offsets = PackedFloat32Array([0,0.56,1])
	_glass.gradient.colors = PackedColorArray([Color("#051723ed"),Color("#06192366"),Color("#08142300")])
	back.name = "Back"
	back.text = "Back"
	back.accessibility_name = "Close Wayglass"
	_skin(back)
	back.add_theme_stylebox_override("normal",_box(Color("#172e38"),Color("#647571"),9))
	back.pressed.connect(dismissed.emit)
	add_child(back)
	scroll.name = "Apps"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.scroll_deadzone = 12
	add_child(scroll)
	_tray.name = "Glass"
	_tray.size_flags_horizontal = SIZE_EXPAND_FILL
	_tray.mouse_filter = MOUSE_FILTER_PASS
	scroll.add_child(_tray)
	_tray.draw.connect(_draw_dock)
	for i: int in APPS.size():
		var b := Button.new()
		b.name = APPS[i][0]
		b.set_meta("id",APPS[i][2])
		b.accessibility_name = APPS[i][0]
		b.accessibility_description = APPS[i][4]
		b.texture_filter = TEXTURE_FILTER_NEAREST
		_skin(b)
		b.draw.connect(_draw_app.bind(b,i))
		b.focus_entered.connect(_remember.bind(i))
		b.pressed.connect(_open.bind(i))
		b.mouse_entered.connect(b.queue_redraw)
		b.mouse_exited.connect(b.queue_redraw)
		_tray.add_child(b)
		rows.append(b)
	_layout()

static func _box(fill: Color, edge: Color, radius: int, border := 1) -> StyleBoxFlat:
	var shape := StyleBoxFlat.new()
	shape.set_corner_radius_all(radius)
	shape.border_color = edge
	shape.bg_color = fill
	shape.set_border_width_all(border)
	shape.set_content_margin_all(0)
	return shape

func _skin(b: Button) -> void:
	b.mouse_filter = MOUSE_FILTER_PASS
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover",_box(Color("#a1e9fd13"),Color("#a8e1d67f"),11))
	b.add_theme_stylebox_override("pressed",_box(Color("#efc07345"),GOLD,11))
	b.add_theme_stylebox_override("focus",_box(Color("#f3d4830f"),GOLD,11,2))
	for key: String in ["font_color","font_focus_color","font_hover_color","font_pressed_color"]:
		b.add_theme_color_override(key,PEARL)

func present(s: State, factor: float = 1.0, touch: bool = false, pad: bool = false) -> void:
	if not s: return
	if _last_record != s.get_instance_id():
		_last_record = s.get_instance_id()
		_focus = 0
		scroll.scroll_vertical = 0
	_day = s.day
	_minute = s.minute
	_weather = s.weather
	_factor = clampf(factor,1.0,2.0)
	_touch = touch
	_pad = pad
	clock_text = "%02d:%02d"%[_minute/60,_minute%60]
	weather_text = "%s %d  ·  %s"%[Vitals.SEASONS[((_day-1)/7)%4],(_day-1)%7+1,_weather.capitalize()]
	accessibility_name = "Wayglass, "+clock_text+", "+weather_text
	_paint_sky()
	show()
	_layout()
	_restore.call_deferred()

func _restore() -> void:
	if not is_visible_in_tree() or rows.is_empty(): return
	rows[_focus].grab_focus()
	scroll.ensure_control_visible(rows[_focus])

func close() -> void:
	hide()

func _remember(index: int) -> void:
	_focus = index

func _open(index: int) -> void:
	if not is_visible_in_tree(): return
	_remember(index)
	action.emit(APPS[index][2])

func shortcut(event: InputEvent) -> bool:
	if not is_visible_in_tree(): return false
	if event.is_pressed() and (event is InputEventKey or event is InputEventScreenTouch or event is InputEventJoypadButton):
		var touch_input := event is InputEventScreenTouch
		var pad_input := event is InputEventJoypadButton
		if _touch!=touch_input or _pad!=pad_input:
			_touch = touch_input
			_pad = pad_input
			for b: Button in rows: b.queue_redraw()
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ed_pause"):
		dismissed.emit()
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode>=KEY_1 and event.keycode<=KEY_9:
			_open(event.keycode-KEY_1)
			return true
		if event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
			_page(1 if event.keycode==KEY_PAGEDOWN else -1)
			return true
	if event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
		_page(1 if event.button_index==JOY_BUTTON_RIGHT_SHOULDER else -1)
		return true
	return false

func _page(direction: int) -> void:
	var stride := maxi(1,floori(scroll.size.y/maxf(rows[0].size.y+8,1.0)))*_columns
	_focus = clampi(_focus+direction*stride,0,rows.size()-1)
	_restore()

func _layout() -> void:
	if rows.size()!=APPS.size() or size.x<=0 or size.y<=0: return
	var bounds := Touch.safe_bounds(size)
	var ratio := 1.0
	var window := DisplayServer.window_get_size()
	if (_touch or OS.has_feature("mobile")) and window.x>=320:
		ratio = maxf(1.0,size.x/window.x)
	arrange(bounds,ratio)

func arrange(bounds: Rect2, ratio: float) -> void:
	var px := clampf(ratio,1.0,maxf(1.0,minf(bounds.size.y/155.0,bounds.size.x/170.0)))
	var unit := maxf(_factor,px*0.69)
	_points = roundi(16*unit)
	_target = 48*px
	var pad := minf(24,minf(bounds.size.y,bounds.size.x)*0.029)
	var w := minf(bounds.size.x-2*pad,maxf(472*unit,380*minf(2,px)))
	var h := minf(bounds.size.y-2*pad,665*unit)
	frame = Rect2((bounds.get_center()-Vector2(w,h)*0.5).round(),Vector2(w,h).floor())
	var rim := clampf(w*0.026,11.0,18.0)
	_screen = frame.grow(-rim)
	var header := maxf(_target,48*minf(unit,1.38))
	var small := _screen.size.y<610*unit
	var inset := minf(16*unit,w*0.04)
	_banner = Rect2(_screen.position+Vector2(inset,rim),Vector2(_screen.size.x-2*inset,header))
	back.custom_minimum_size = Vector2.ONE*_target
	back.add_theme_font_size_override("font_size",_points)
	back.size = Vector2(maxf(_target,82*unit),header)
	back.position = (_banner.end-back.size).round()
	var sky_y := _banner.end.y+10
	var tail := 21.0
	var sky_h := minf((106 if small else 146)*unit,_screen.size.y*0.255)
	_sky = Rect2(Vector2(_screen.position.x,sky_y).round(),Vector2(_screen.size.x,sky_h).round())
	var top := _sky.end.y+10
	scroll.position = Vector2(_banner.position.x,top)
	scroll.size = Vector2(_banner.size.x,_screen.end.y-top-tail).floor()
	var gap := roundf(minf(11,7.0*unit))
	var viewport := scroll.size.x-14
	var min_w := maxf(_target,90*unit)
	_columns = clampi(floori((viewport+gap)/(min_w+gap)),1,4)
	var n := ceili(float(rows.size())/_columns)
	var row_h := maxf(_target,maxf(70*unit,minf(130*unit,(scroll.size.y-gap*n-6)/n)))
	var height := n*row_h+gap*(n-1)+8
	if height<=scroll.size.y:
		viewport = scroll.size.x
	_tray.custom_minimum_size.y = ceilf(height)
	var width := floorf((viewport-gap*(_columns-1))/_columns)
	for i: int in rows.size():
		var b := rows[i]
		b.custom_minimum_size = Vector2.ONE*_target
		b.position = Vector2((i%_columns)*(width+gap),floori(float(i)/_columns)*(row_h+gap)+(8 if i>=8 and _columns==4 else 0)).round()
		b.size = Vector2(width,floorf(row_h))
		b.focus_neighbor_top = b.get_path_to(rows[i-_columns] if i>=_columns else back)
		b.focus_neighbor_bottom = b.get_path_to(rows[i+_columns] if i+_columns<rows.size() else back)
		b.focus_neighbor_left = b.get_path_to(rows[i-1] if i>0 else back)
		b.focus_neighbor_right = b.get_path_to(rows[i+1] if i+1<rows.size() else back)
		b.focus_previous = b.focus_neighbor_left
		b.focus_next = b.focus_neighbor_right
		b.queue_redraw()
	back.focus_neighbor_left = back.get_path_to(rows[0])
	back.focus_neighbor_top = back.get_path_to(rows.back())
	back.focus_neighbor_bottom = back.get_path_to(rows[0])
	back.focus_neighbor_right = back.get_path_to(rows.back())
	back.focus_next = back.focus_neighbor_bottom
	back.focus_previous = back.focus_neighbor_top
	_tray.queue_redraw()
	queue_redraw()
	if is_visible_in_tree() and rows.has(get_viewport().gui_get_focus_owner()):
		scroll.ensure_control_visible.call_deferred(rows[_focus])

func _paint_sky() -> void:
	var sunlight := sin((_minute-360.0)*PI/720.0)
	var day := smoothstep(-0.20,0.34,sunlight)
	var dawn := 1.0-smoothstep(0,0.7,absf(sunlight))
	var muted := 0.0 if _weather=="clear" else 0.47
	var upper := Color("#081632").lerp(Color("#135574"),day).lerp(Color("#444960"),muted)
	var low := Color("#274776").lerp(Color("#79cccb"),day).lerp(Color("#e99769"),dawn)
	low = low.lerp(Color("#748c9c"),muted)
	_horizon.gradient.colors=PackedColorArray([upper,low,Color("#091e32")])

func _draw() -> void:
	if frame.size.y<=0: return
	draw_rect(Rect2(Vector2.ZERO,size),Color("#0007139f"))
	var shell := _box(Color("#463127"),Color("#e3b56e"),39,2)
	shell.shadow_size = 26
	shell.shadow_color = Color("#00030ab9")
	draw_style_box(shell,frame)
	draw_style_box(_box(Color("#807053"),Color("#ffe5ab"),36),frame.grow(-3))
	draw_style_box(_box(Color("#071420"),Color("#2b201f"),34,2),frame.grow(-6))
	draw_style_box(_box(INK,Color("#314f56"),25),_screen)
	var mid := frame.get_center().x
	var bar := Vector2(mid,frame.position.y+7)
	draw_line(bar-Vector2(28,0),bar+Vector2(28,0),Color("#241b17"),4,true)
	draw_circle(bar+Vector2(37,0),2.5,BLUE,true,-1,true)
	var edge := Vector2(frame.end.x+2,frame.position.y+frame.size.y*0.32)
	draw_style_box(_box(Color("#91653f"),GOLD,2),Rect2(edge,Vector2(4,53)))
	var low := Vector2(mid,_screen.end.y-9)
	draw_line(low-Vector2(34,0),low+Vector2(34,0),Color("#98c5c3"),3,true)
	var area := Rect2(_banner.position,Vector2(back.position.x-_banner.position.x-8,_banner.size.y))
	var icon := _art.get_icon("mark")
	var edge_px := minf(52,area.size.y*0.86)
	draw_texture_rect(icon,Rect2(area.position+Vector2(0,(area.size.y-edge_px)*0.5),Vector2.ONE*edge_px),false)
	area.position.x+=edge_px+12
	area.size.x-=edge_px+12
	_letter(self,area,"Wayglass",DISPLAY,roundi(_points*1.62),GOLD)
	_landscape()

static func _letter(c: Control, area: Rect2, line: String, font: Font, pts: int, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var span := font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,pts).x
	if span>area.size.x: pts = maxi(1,floori(pts*area.size.x/span))
	var y := area.get_center().y+(font.get_ascent(pts)-font.get_descent(pts))*0.5
	c.draw_string(font,Vector2(area.position.x,y).round(),line,align,area.size.x,pts,color)

func _landscape() -> void:
	draw_texture_rect(_horizon,_sky,false)
	var w := _sky.size.x
	var h := _sky.size.y
	var base := _sky.position
	var sun := Vitals.daylight(_minute)
	var tone := Color("#ffe3a0") if sun else Color("#c3ddff")
	var sky_pos := base+Vector2(w*0.765,h*0.31)
	var r := minf(h*0.135,w*0.056)
	draw_texture_rect(_halo,Rect2(sky_pos-Vector2.ONE*r*3,Vector2.ONE*r*6),false,Color(tone,0.72))
	if sun:
		for i: int in 12:
			var u := Vector2.from_angle(i*PI/6)
			draw_line(sky_pos+u*r*1.25,sky_pos+u*r*1.50,Color(tone,0.76),2,true)
		draw_circle(sky_pos,r,tone,true,-1,true)
	else:
		for i: int in 21:
			var p := base+Vector2(w*fmod(i*0.4187,1.0),h*(0.04+0.36*fmod(i*0.754,1.0)))
			draw_circle(p,1.2,Color("#ffedbd"))
		_calendar._sky(self,sky_pos,r*1.32,_day,_minute)
	for layer: int in 3:
		var points := PackedVector2Array([base+Vector2(0,h)])
		for i: int in 37:
			var u := float(i)/36.0
			var n := sin(i*0.42+layer*2.0)*0.092 + sin(i*1.23+layer)*0.037
			points.append(base+Vector2(w*u,h*(0.516+0.139*layer+n)))
		points.append(_sky.end)
		draw_colored_polygon(points,[Color("#487b89"),Color("#245162"),INK][layer].lerp(INK,0.53 if not sun else 0.0))
	for i: int in 18:
		var p := base+Vector2(w*(0.49+i*0.028),h*0.887)
		var high := h*(0.095+fmod(float(i*19),11)*0.013)
		draw_colored_polygon(PackedVector2Array([p+Vector2(-6,0),p-Vector2(0,high),p+Vector2(6,0)]),INK)
	if _weather in ["rain","storm","drizzle","snow"]:
		for i: int in 52:
			var p := base+Vector2(w*(0.44+0.54*fmod(i*0.7543,1)),h*(0.03+0.79*fmod(i*0.3164,1)))
			if _weather=="snow": draw_circle(p,1.9,Color("#f9feffb3"))
			else: draw_line(p,p+Vector2(-3,7),Color("#e5fcff6f"),1.3,true)
	draw_texture_rect(_glass,_sky,false)
	var font := get_theme_default_font()
	var origin := base+Vector2(w*0.056,h*0.10)
	_letter(self,Rect2(origin,Vector2(w*0.45,h*0.47)),clock_text,font,roundi(h*0.37),PEARL)
	_letter(self,Rect2(origin+Vector2(0,h*0.48),Vector2(w*0.58,h*0.27)),weather_text,font,_points,Color("#c8e8e3"))
	draw_line(base,base+Vector2.RIGHT*w,Color("#89cfd658"),1)
	draw_line(base+Vector2.DOWN*h,_sky.end,Color("#89cfd658"),1)

func _draw_dock() -> void:
	if rows.size()!=APPS.size() or _columns!=4: return
	var start := Vector2(0,rows[8].position.y-4)
	var extent := Vector2(rows.back().get_rect().end.x,rows.back().size.y+8)
	_tray.draw_style_box(_box(Color("#1c4148af"),Color("#84b3af51"),14),Rect2(start,extent))

func _draw_app(b: Button, i: int) -> void:
	var active := b.has_focus() or b.is_hovered()
	var color := Color(APPS[i][3])
	var available := b.size.y-1.65*_points
	var side := floorf(minf(available-8,b.size.x*0.68))
	if side<5: return
	var tile := Rect2(Vector2((b.size.x-side)*0.5,(available-side)*0.5+2).round(),Vector2.ONE*side)
	var shape := _box(INK.lerp(color,0.28 if active else 0.19),Color(color,0.9 if active else 0.59),roundi(side*0.22))
	b.draw_style_box(shape,tile)
	b.draw_style_box(_box(Color.TRANSPARENT,Color(color,0.15),roundi(side*0.18)),tile.grow(-4))
	var cap := tile.position+Vector2(side*0.26,2)
	b.draw_line(cap,cap+Vector2(side*0.48,0),Color(PEARL,0.46),2.0,true)
	var icon := _art.get_icon(APPS[i][1])
	if icon:
		var area := tile.grow(-floorf(side*0.129))
		b.draw_texture_rect(icon,Rect2(area.position+Vector2(0,2),area.size),false,Color("#07112080"))
		b.draw_texture_rect(icon,area,false)
	_letter(b,Rect2(3,available,b.size.x-6,b.size.y-available-3),APPS[i][0],b.get_theme_default_font(),_points,GOLD if active else PEARL,HORIZONTAL_ALIGNMENT_CENTER)
	if not _touch and not _pad and i<9:
		var key := Rect2(3,1,20,22)
		_letter(b,key,str(i+1),b.get_theme_default_font(),13,Color("#92babd"),HORIZONTAL_ALIGNMENT_CENTER)
