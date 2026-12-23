extends Button
## Tile art and focus. The item's command always comes from its original row.
const GOLD := Color("#ffda8c")
const JADE := Color("#81e5c6")
const GRADES := [Color("#90b8c0"),Color("#d3e5f4"),Color("#ffd475"),Color("#cbb2ff"),Color("#ffa293")]
const INK := Color("#0a1923")
var entry: Dictionary
var accent: Color
var art: Texture2D
var active := false
var number := 0
var _px := 16
var _title := Label.new()
var _pad := 8
var _keyboard := false

static func edge(fill: Color, line: Color, width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = line
	style.set_border_width_all(width)
	style.set_corner_radius_all(7)
	style.set_content_margin_all(0)
	return style

func configure(item: Dictionary, sprite: Texture2D, index: int, factor: float, keyboard: bool) -> void:
	entry = item
	number = index+1
	set_meta("id",item.id)
	art = sprite
	mouse_filter = MOUSE_FILTER_PASS
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	texture_filter = TEXTURE_FILTER_NEAREST
	size_flags_horizontal = SIZE_EXPAND_FILL
	accessibility_name = item.label
	accessibility_description = item.get("detail","")
	if item.has("description"):
		accessibility_description += "  "+str(item.get("attributes",""))+"  "+str(item.description)
	_keyboard = keyboard
	_px = roundi(16*factor)
	_pad = maxi(7,roundi(4.5*factor))
	accent = GRADES[clampi(item.get("grade",0),0,4)]
	if not item.get("trait_name","").is_empty():
		accent = Color("#bda3f6")
	if not item.has("category"):
		accent = GOLD
	_title.text = item.get("short_name",item.label)
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size",_px)
	_title.add_theme_color_override("font_color",Color("#edeee2"))
	_title.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_title)
	_title.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_title.offset_left = 5
	_title.offset_right = -5
	_title.offset_bottom = -_pad
	_title.offset_top = -_pad-ceilf(_px*1.55)
	add_theme_stylebox_override("hover",edge(Color("#264651"),accent))
	add_theme_stylebox_override("pressed",edge(Color("#52412f"),GOLD))
	add_theme_stylebox_override("focus",edge(Color.TRANSPARENT,GOLD,2))
	select_item(false)

func select_item(value: bool) -> void:
	active = value
	var fill := Color("#193340") if entry.has("category") else Color("#302b28")
	add_theme_stylebox_override("normal",edge(Color("#2f4343") if value else fill, GOLD if value else Color(accent,0.42),2 if value else 1))
	_title.add_theme_color_override("font_color",GOLD if active else Color("#deebe7"))
	queue_redraw()

func _draw() -> void:
	var font := get_theme_default_font()
	var bottom := _title.position.y
	var side := floorf(minf(size.x*0.61,bottom*0.81))
	var center := Vector2(size.x*0.5,bottom*0.53).round()
	if art:
		var area := Rect2((center-Vector2.ONE*side*0.5).round(),Vector2.ONE*side)
		draw_circle(center,side*0.53,Color(accent,0.065))
		draw_texture_rect(art,Rect2(area.position+Vector2(0,3),area.size),false,Color(INK,0.55))
		draw_texture_rect(art,area,false)
	var y := _pad+font.get_ascent(_px)
	if _keyboard and number<=9:
		draw_string(font,Vector2(_pad,y),str(number),HORIZONTAL_ALIGNMENT_LEFT,-1,_px,Color("#a3c1be"))
	var amount: int = entry.get("amount",0)
	if amount>0 and not entry.has("condition"):
		var tally := "×"+str(amount)
		var at := Vector2(size.x-_pad-font.get_string_size(tally,HORIZONTAL_ALIGNMENT_LEFT,-1,_px).x,y)
		var badge := Rect2(at.x-4,_pad-1,size.x-at.x-_pad+8,_px*1.31)
		draw_rect(badge,Color("#0c1c27d9"))
		draw_string_outline(font,at,tally,HORIZONTAL_ALIGNMENT_LEFT,-1,_px,2,INK)
		draw_string(font,at,tally,HORIZONTAL_ALIGNMENT_LEFT,-1,_px,Color("#fff0cf"))
	if entry.get("equipped",false) or entry.id=="fins:off":
		var pos := Vector2(size.x-_pad-_px*0.52, _pad+_px*0.52 if entry.has("condition") else bottom-_px*0.7)
		draw_circle(pos,_px*0.57,JADE,true,-1,true)
		draw_polyline(PackedVector2Array([pos+Vector2(-0.32,-0.02)*_px,pos+Vector2(-0.1,0.22)*_px,pos+Vector2(0.32,-0.24)*_px]),INK,maxf(2,_px*0.13),true)
	if entry.has("condition"):
		var strip := Rect2(_pad,bottom-4,size.x-_pad*2,3)
		draw_rect(strip,INK)
		strip.size.x *= entry.condition/100.0
		draw_rect(strip,JADE if entry.condition>24 else Color("#ff936b"))
	for i: int in clampi(entry.get("grade",0),0,4):
		var mark := Vector2(_pad+4+i*10,bottom-6)
		draw_colored_polygon(PackedVector2Array([mark+Vector2.UP*4,mark+Vector2.RIGHT*3,mark+Vector2.DOWN*4,mark+Vector2.LEFT*3]),accent)
