extends Button
## Native input, shortcuts and accessibility with a bespoke painted face.
const GOLD := Color("#ffda90")
const PEARL := Color("#fff2da")
const MIST := Color("#d5e1e4")
var featured := false
var location := ""
var typeface: Font
var _frame := StyleBoxFlat.new()

func configure(id: String, caption: String) -> void:
	name = id
	set_meta("id",id)
	text = caption
	accessibility_name = caption
	clip_text = true
	focus_mode = FOCUS_ALL
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for key: String in ["normal","pressed","hover","hover_pressed","focus","disabled"]:
		add_theme_stylebox_override(key,StyleBoxEmpty.new())
	for key: String in ["font_color","font_focus_color","font_pressed_color","font_hover_color","font_hover_pressed_color","font_disabled_color"]:
		add_theme_color_override(key,Color.TRANSPARENT)
	_frame.set_border_width_all(1)
	_frame.set_corner_radius_all(4)
	_frame.shadow_size = 10
	_frame.shadow_color = Color("#02090f66")
	_frame.shadow_offset = Vector2(0,3)

static func fit(font: Font, value: String, desired: float, width: float) -> int:
	var px := maxi(1,roundi(desired))
	var measured := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	if measured > width:
		px = maxi(1,floori(px*width/measured))
	return px

static func write(canvas: CanvasItem, font: Font, value: String, center: Vector2, px: int, tint: Color) -> void:
	var left := center.x-font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*0.5
	var top := center.y+(font.get_ascent(px)-font.get_descent(px))*0.5
	canvas.draw_string(font,Vector2(left,top).round(),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

static func diamond(canvas: CanvasItem, point: Vector2, radius: Vector2, tint: Color, filled: bool) -> void:
	var vertices := PackedVector2Array([point+Vector2.UP*radius.y,point+Vector2.RIGHT*radius.x,point+Vector2.DOWN*radius.y,point+Vector2.LEFT*radius.x])
	if filled:
		canvas.draw_colored_polygon(vertices,tint)
	else:
		vertices.append(vertices[0])
		canvas.draw_polyline(vertices,tint,maxf(1.0,radius.y*0.06),true)

func _draw() -> void:
	if not typeface or size.x < 1.0:
		return
	var hot := is_hovered() or has_focus()
	var pixels := float(get_theme_font_size("font_size"))
	if featured:
		_paint_primary(hot,pixels)
		return
	var foot := name == &"options" or name == &"credits"
	var notice := text.contains("\n")
	var icon_w := minf(pixels*1.55,size.x*0.25) if name == &"options" else 0.0
	var caption := text.get_slice("\n",0)
	var px := fit(typeface,caption,minf(pixels,size.y*(0.42 if notice else 0.65)),size.x-icon_w-4)
	var pos := size*0.5+Vector2(icon_w*0.5,0)
	if notice:
		pos.y = size.y*0.28
		var note := text.get_slice("\n",1)
		var note_px := fit(typeface,note,minf(pixels,size.y*0.36),size.x)
		write(self,typeface,note,Vector2(size.x*0.5,size.y*0.74),note_px,GOLD)
	if icon_w > 0:
		var start_x := pos.x-typeface.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*0.5
		_gear(Vector2(start_x-icon_w*0.60,pos.y),minf(icon_w*0.36,px*0.54))
	write(self,typeface,caption,pos,px,GOLD if hot else (MIST if foot else PEARL))
	if hot:
		var y := size.y-2.0
		draw_line(Vector2(size.x*0.12,y),Vector2(size.x*0.88,y),GOLD,2.0 if button_pressed else 1.0,true)

func _gear(at: Vector2, radius: float) -> void:
	var outline := PackedVector2Array()
	for i: int in 33:
		var dir := Vector2.from_angle(TAU*(i+0.5)/32.0)
		outline.append(at+dir*radius*(1.0 if i%4 in [1,2] else 0.78))
	var width := maxf(1.0,radius*0.115)
	draw_polyline(outline,GOLD,width,true)
	draw_arc(at,radius*0.35,0,TAU,22,GOLD,width,true)

func _paint_primary(hot: bool, pixels: float) -> void:
	var returning := not location.is_empty()
	_frame.border_color = PEARL if hot else Color("#e4b567")
	var ink := Color("#1a333aee") if returning else Color("#f6d490")
	if is_hovered():
		ink = ink.lightened(0.10)
	_frame.bg_color = ink.darkened(0.18) if button_pressed else ink
	var rect := Rect2(Vector2.ZERO,size)
	draw_style_box(_frame,rect)
	var edge := Color("#f6d69766") if returning else Color("#845122aa")
	draw_rect(rect.grow(-4.0),edge,false,1.0)
	draw_line(Vector2(6,1),Vector2(size.x-6,1),Color("#fff3ce4d"),1.0)
	if hot:
		draw_rect(rect.grow(-1.0),Color(GOLD,0.55),false,1.5)
	for x: float in [0.0,size.x]:
		diamond(self,Vector2(x,size.y*0.5),Vector2.ONE*clampf(size.y*0.05,3,7),GOLD,true)
	if not returning:
		var font_px := fit(typeface,text,minf(pixels,size.y*0.52),size.x*0.87)
		write(self,typeface,text,size*0.5,font_px,Color("#311f16"))
		return
	var unit := minf(size.x/422.0,size.y/100.0)
	var y := size.y*0.5
	var x0 := 95*unit
	var area := size.x-x0-48*unit
	var heading := fit(typeface,text,minf(pixels,size.y*0.40),area)
	var font := get_theme_default_font()
	var detail := fit(font,location,minf(pixels*0.64,size.y*0.26),area)
	var a := typeface.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,heading).x
	var b := font.get_string_size(location,HORIZONTAL_ALIGNMENT_LEFT,-1,detail).x
	write(self,typeface,text,Vector2(x0+a*0.5,size.y*0.355),heading,GOLD)
	write(self,font,location,Vector2(x0+b*0.5,size.y*0.697),detail,PEARL)
	var p := Vector2(46*unit,y)
	diamond(self,p,Vector2(26,29)*unit,Color(GOLD,0.72),false)
	diamond(self,p,Vector2(20,22)*unit,Color(GOLD,0.55),false)
	var stroke := maxf(1.0,1.55*unit)
	for offset: float in [11.0,6.0]:
		var gate := PackedVector2Array()
		for local: Vector2 in [Vector2(-offset,8),Vector2(-offset,1-offset*0.5),Vector2(0,-offset),Vector2(offset,1-offset*0.5),Vector2(offset,8)]:
			gate.append(p+local*unit)
		draw_polyline(gate,GOLD,stroke,true)
	draw_line(p+Vector2(-13,8)*unit,p+Vector2(13,8)*unit,GOLD,stroke,true)
	diamond(self,p+Vector2(0,3)*unit,Vector2(2,4)*unit,GOLD,true)
	var tip := Vector2(size.x-24*unit,y)
	draw_polyline(PackedVector2Array([tip+Vector2(-8,-8)*unit,tip,tip+Vector2(-8,8)*unit]),GOLD,stroke,true)
