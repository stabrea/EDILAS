extends RefCounted
## The circular ink is deliberately smaller than each square input surface.
const Icons = preload("res://icons/icons.gd")
const GLYPHS := {"attack":"sword","heavy":"hammer","guard":"shield","imprint":"mark",
	"interact":"key","switch":"return","dodge":"lightning","next":"arrow","pause":"settings","page":"book"}
const INK := Color("#071019")
const GOLD := Color("#ffdf95")
var _icons := Icons.new()
var weapon := "sword"
var use_icon := "key"

func stick(c: Control, origin: Vector2, radius: float, axis: Vector2, style: Dictionary, contrast: bool) -> void:
	if radius < 1.0:
		return
	var color: Color = style.label
	var shadow := Color(INK,0.8*color.a)
	var base := radius*0.88
	c.draw_circle(origin,base,Color(INK,style.fill.a*(1.0 if contrast else 0.42)))
	c.draw_arc(origin,base,0,TAU,48,shadow,4.0,true)
	c.draw_arc(origin,base,0,TAU,48,Color(color,0.72*color.a),1.65,true)
	for u: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		var side := u.orthogonal()
		var at := origin + u*radius
		var active := axis.dot(u)>0.0
		var tint := GOLD if active else color
		c.draw_circle(at,radius*0.32,Color("#29565b") if active else Color(INK,minf(0.94,style.fill.a*1.48)),true,-1.0,true)
		var chevron := PackedVector2Array([at+side*radius*0.137-u*radius*0.06,at+u*radius*0.085,at-side*radius*0.137-u*radius*0.06])
		c.draw_polyline(chevron,shadow,radius*0.079,true)
		c.draw_polyline(chevron,tint,radius*0.048,true)
	var down := axis.length_squared()>0.0
	var thumb := origin+axis.normalized()*radius*0.51
	c.draw_circle(thumb,0.285*radius,Color("#29565be4") if down else Color(INK,minf(0.88,style.fill.a*1.5)),true,-1.0,true)
	c.draw_arc(thumb,0.285*radius,0,TAU,32,GOLD if down else color,2.0,true)
	c.draw_circle(thumb,0.064*radius,GOLD if down else color)

func key(c: Control, id: String, text: String, rect: Rect2, style: Dictionary, pressed: bool, compact: bool, contrast: bool) -> void:
	var prime := id=="attack" or id=="interact"
	var radius := rect.size.x*(0.47 if prime or compact or contrast else 0.417)
	var center := rect.get_center().round()
	var label: Color = style.label
	var gold := Color(GOLD,label.a)
	var shadow := Color(INK,label.a*0.88)
	var edge: Color = gold if pressed or prime else Color("#c0d7d4",0.83*label.a)
	var fill: Color = style.fill
	if not pressed and not contrast:
		fill.a = minf(0.52,fill.a*1.54)
	c.draw_circle(center,radius,fill,true,-1.0,true)
	c.draw_arc(center,radius,0,TAU,36,shadow,style.outline_width+2.4,true)
	c.draw_arc(center,radius,0,TAU,36,edge,style.outline_width,true)
	if prime:
		c.draw_arc(center,radius-4.0,-2.25,-0.89,12,gold,1.55,true)
	var glyph: String = "return" if text=="Undo" else GLYPHS[id]
	if id=="attack" and weapon in ["sword","dagger","bow","spear","staff","hammer","axe"]:
		glyph = weapon
	elif id=="interact":
		glyph = use_icon
	var icon := _icons.get_icon(glyph)
	var size := roundf(radius*(0.72 if prime else 0.68))
	var src := Rect2((center-Vector2(size*0.5,radius*0.64)).round(),Vector2.ONE*size)
	if icon:
		c.draw_texture_rect(icon,src,false,Color(Color.WHITE,label.a))
	var font := c.get_theme_default_font()
	var px := roundi(radius*(0.55 if compact else 0.455))
	var width := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	if width>radius*1.62:
		px = floori(px*radius*1.62/width)
	var baseline := (center+Vector2(-radius,radius*0.56)).round()
	c.draw_string_outline(font,baseline,text,HORIZONTAL_ALIGNMENT_CENTER,radius*2,px,3,shadow)
	c.draw_string(font,baseline,text,HORIZONTAL_ALIGNMENT_CENTER,radius*2,px,gold if prime else label)
