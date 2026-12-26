extends Button
## The row and its exact action identify each instance, even on a shared icon.
const Ink = preload("res://ui/hearth_ink.gd")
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
var _pad := 8
var _keyboard := false

static func edge(fill: Color, line: Color, width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = line
	style.set_border_width_all(width)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(0)
	return style

func configure(item: Dictionary, sprite: Texture2D, index: int, factor: float, keyboard: bool) -> void:
	entry = item
	number = index+1
	set_meta("id",item.id)
	art = sprite
	mouse_filter = MOUSE_FILTER_PASS
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	texture_filter = TEXTURE_FILTER_LINEAR
	size_flags_horizontal = SIZE_EXPAND_FILL
	accessibility_name = item.label
	accessibility_description = item.get("detail","")
	if item.has("description"):
		accessibility_description += "  "+str(item.get("attributes",""))+"  "+str(item.description)
	_keyboard = keyboard
	_px = roundi(22*factor)
	_pad = maxi(8,roundi(5.0*factor))
	accent = GRADES[clampi(item.get("grade",0),0,4)]
	if not item.get("trait_name","").is_empty():
		accent = Color("#bda3f6")
	if not item.has("category"):
		accent = GOLD
	add_theme_stylebox_override("hover",edge(Color("#264651"),accent))
	add_theme_stylebox_override("pressed",edge(Color("#52412f"),GOLD))
	add_theme_stylebox_override("focus",edge(Color.TRANSPARENT,GOLD,2))
	select_item(false)

func select_item(value: bool) -> void:
	active = value
	var fill := Color("#1b333ac9") if entry.has("category") else Color("#132a3166")
	add_theme_stylebox_override("normal",edge(Color("#343729") if value else fill, GOLD if value else Color(accent,0.35),2 if value else 1))
	queue_redraw()

func _draw() -> void:
	var font := get_theme_default_font()
	var tile := minf(size.x,size.y)
	var px := mini(_px,maxi(13,roundi(tile*.2)))
	var side := floorf(tile*.81)
	var center := (size*.5).round()
	if active:
		var rim:=edge(Color.TRANSPARENT,Color(GOLD,.48))
		rim.set_corner_radius_all(5)
		draw_style_box(rim,Rect2(Vector2.ZERO,size).grow(-5))
	if not entry.has("category"):
		side = tile*.39
		center.y = size.y*.36
		Ink.glyph(self,"journal" if entry.id=="page:recipes" else "mark",center,side)
		draw_string(font,Vector2(5,size.y*.82),"Recipes" if entry.id=="page:recipes" else "Effects",HORIZONTAL_ALIGNMENT_CENTER,size.x-10,mini(px,roundi(size.x*.19)),GOLD)
	elif art:
		var area := Rect2((center-Vector2.ONE*side*0.5).round(),Vector2.ONE*side)
		draw_texture_rect(art,Rect2(area.position+Vector2(0,5),area.size),false,Color("#020a1099"))
		draw_texture_rect(art,area,false)
	if _keyboard and number<=9:
		var origin:=Vector2(_pad,_pad+font.get_ascent(px-4))
		draw_string_outline(font,origin,str(number),HORIZONTAL_ALIGNMENT_LEFT,-1,px-4,4,INK)
		draw_string(font,origin,str(number),HORIZONTAL_ALIGNMENT_LEFT,-1,px-4,Color("#b9cecf"))
	var amount: int = entry.get("amount",0)
	if amount>0 and not entry.has("condition"):
		var tally := str(amount)
		var at := Vector2(size.x-_pad-font.get_string_size(tally,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x,size.y-_pad)
		draw_string_outline(font,at,tally,HORIZONTAL_ALIGNMENT_LEFT,-1,px,5,Color("#051016ed"))
		draw_string(font,at,tally,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color("#fff0cf"))
	if entry.get("equipped",false) or entry.id=="fins:off":
		var pos := Vector2(size.x-_pad-px*0.43, _pad+px*0.43)
		draw_circle(pos,px*.48,JADE,true,-1,true)
		draw_polyline(PackedVector2Array([pos+Vector2(-0.25,-0.02)*px,pos+Vector2(-0.1,0.18)*px,pos+Vector2(0.25,-0.20)*px]),INK,maxf(2,px*0.12),true)
	if entry.has("condition"):
		var strip := Rect2(_pad,size.y-_pad-3,size.x-_pad*2,3)
		draw_rect(strip,INK)
		strip.size.x *= entry.condition/100.0
		draw_rect(strip,JADE if entry.condition>24 else Color("#ff936b"))
	for i: int in clampi(entry.get("grade",0),0,4):
		var mark := Vector2(_pad+4+i*10,size.y-_pad-(11 if entry.has("condition") else 4))
		draw_colored_polygon(PackedVector2Array([mark+Vector2.UP*4,mark+Vector2.RIGHT*3,mark+Vector2.DOWN*4,mark+Vector2.LEFT*3]),accent)
