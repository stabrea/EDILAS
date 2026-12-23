extends Control
## Guest receives a local survey, never a copy of the host record.
var packet := {}
func _init() -> void:
	custom_minimum_size = Vector2(248,180)
	mouse_filter = MOUSE_FILTER_IGNORE
func sync(data: Dictionary) -> void:
	if packet==data: return
	packet = data
	queue_redraw()

const FLOOR := [Color("#224348"),Color("#506171"),Color("#195174"),Color("#6f6951"),Color("#774038"),Color("#375569")]
const GOLD := Color("#ffdc99")
const ICE := Color("#8eeff0")
const CORAL := Color("#ff816b")
const INK := Color("#0a1c27")

static func _point(p: Vector2, center: Vector2, scale_px: float) -> Vector2:
	return center + Vector2(p.x-p.y,(p.x+p.y)*0.61)*scale_px

func _caption(label: String, baseline: float, color: Color, direction: HorizontalAlignment) -> void:
	var font_size := clampi(floori(size.x/22.0),12,18)
	var font := get_theme_default_font()
	var width := size.x-16
	if font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>width:
		font_size = maxi(9,floori(font_size*width/font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x))
	draw_string(font,Vector2(8,baseline),label,direction,width,font_size,color)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	var center := size*0.5
	var unit := maxf(1,minf((size.x-28.0)/18.0,(size.y-60.0)/11.0))
	if packet.is_empty() or packet.get("paused",true):
		_caption("Host paused" if packet else "Waiting for a signal",center.y+5,GOLD,HORIZONTAL_ALIGNMENT_CENTER)
		return
	var cells: PackedByteArray = packet.cells
	var skew := PackedVector2Array([Vector2(0,-0.61),Vector2.RIGHT,Vector2(0,0.61),Vector2.LEFT])
	for lane in 17:
		for x in range(maxi(0,lane-8),mini(9,lane+1)):
			var y := lane-x
			var id := int(cells[x+y*9])
			var tile := _point(Vector2(x-4,y-4),center,unit)
			var diamond := PackedVector2Array()
			for offset in skew:
				diamond.append(tile+offset*unit*0.965)
			if id==1:
				draw_colored_polygon(diamond,FLOOR[id].darkened(0.35))
				for i in 4: diamond[i].y-=unit*0.35
			draw_colored_polygon(diamond,FLOOR[id])
	var lead := _point(packet.pilot,center,unit)
	var ally := _point(packet.spirit,center,unit)
	var radius := clampf(unit*0.42,4.0,8.5)
	draw_line(lead,ally,Color(ICE,0.56),1.6,true)
	for foe: Vector2 in packet.threats:
		var spot := _point(foe,center,unit)
		draw_circle(spot,radius+2,INK)
		draw_colored_polygon(PackedVector2Array([spot+Vector2(-1.0,-0.65)*radius,spot+Vector2(1.0,-0.65)*radius,spot+Vector2(0.0,1.2)*radius]),CORAL)
	draw_circle(lead,radius*1.24,INK)
	draw_circle(lead,radius,GOLD)
	draw_arc(ally,radius*1.4,0.0,TAU,24,INK,3.5,true)
	draw_arc(ally,radius*1.4,0.0,TAU,24,ICE,2.0,true)
	draw_circle(ally,radius*0.6,ICE)
	var mend := "Mend ready" if packet.cooldown==0 else "Mend %ds"%packet.cooldown
	_caption("Pilgrim %d%%" % packet.hp,19.0,GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	_caption(mend,19.0,ICE,HORIZONTAL_ALIGNMENT_RIGHT)
	_caption("Enemies %d"%packet.threats.size(),size.y-9,CORAL,HORIZONTAL_ALIGNMENT_LEFT)
	_caption("You · Lantern",size.y-9,ICE,HORIZONTAL_ALIGNMENT_RIGHT)
