extends RefCounted
## Screen-space marks keep their weight at every zoom, above foliage and roofs.
const INK := Color("#101d25")
const GOLD := Color("#ffda87")
const MINT := Color("#82ffcd")
const NAMES := {"home":"Farmhouse","well":"Well","hearth":"Hearth","exit":"Exit",
	"town0":"Community Hall","dungeon0":"Old Mines","altar":"Altar"}

var _plate := StyleBoxFlat.new()
var _label := ""
var _points := 0
var _size := Vector2.ZERO

func _init() -> void:
	_plate.bg_color = Color("#10212af5")
	_plate.set_corner_radius_all(8)
	_plate.set_border_width_all(2)
	_plate.shadow_color = Color("#080a10ac")
	_plate.shadow_size = 3

func layout(destination: Dictionary, foot: Vector2, rise: float, selected: Vector2,
		hero: Vector2, bounds: Rect2, text_scale: float, avoid: Array[Rect2] = []) -> Dictionary:
	var marks := {"selected":selected}
	if not bounds.has_point(foot):
		return marks # The HUD gives direction beyond the edge.
	var label: String = NAMES.get(destination.id,destination.get("name",""))
	if label.length() > 19:
		label = label.left(18).strip_edges()+"…"
	var points := roundi(21 * clampf(text_scale,1.0,1.5))
	if label != _label or points != _points:
		_points = points
		_label = label
		_size = ThemeDB.fallback_font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,points).ceil()+Vector2(26,10)
	var safe := bounds.grow(-14)
	if _size.x > safe.size.x or _size.y > safe.size.y:
		return marks
	# Leave the upper HUD and the pilgrim's head clear. Reverse the pointer
	# for a destination high in the frame, such as the door at first spawn.
	var top := safe.position.y+minf(215,bounds.size.y*0.28)
	var pos := foot-Vector2(_size.x*0.5,rise+30+_size.y)
	var flip := foot.y < top+_size.y+32
	pos.y = maxf(top,foot.y+44 if flip else pos.y)
	if absf(foot.x-hero.x) < _size.x*0.5+42 and pos.y < hero.y+12 and pos.y+_size.y > hero.y-119:
		# The well roof can project across the hero. Keep its title on
		# the same side of the player as its base when there is room.
		if foot.y-hero.y > _size.y+52:
			pos.y = hero.y+16
		else:
			flip = foot.y < safe.position.y+_size.y+32
			pos.y = minf(hero.y-119,foot.y-32)-_size.y if not flip else foot.y+44
	pos = pos.clamp(safe.position,safe.end-_size).round()
	if not avoid.is_empty():
		var body := Rect2(hero-Vector2(44,109),Vector2(88,127))
		var anchor := pos
		var best := INF
		# Try the usual spot first. When a thumb or hint sits there, keep
		# the pointer attached and move the plate to the nearest clear side.
		for offset: Vector2 in [Vector2.ZERO,Vector2(0,-_size.y-29),Vector2(-_size.x-18,0),
				Vector2(_size.x+18,0),Vector2(0,_size.y+36),Vector2(0,-_size.y*2-47),
				Vector2(-_size.x-24,-_size.y-29),Vector2(_size.x+24,-_size.y-29)]:
			var candidate := (anchor+offset).clamp(safe.position,safe.end-_size).round()
			var rect := Rect2(candidate,_size).grow(6)
			if rect.intersects(body):continue
			var cost := offset.length()
			for other: Rect2 in avoid:
				if rect.intersects(other):cost += 200.0+rect.intersection(other).get_area()
			if cost<best:
				best=cost
				pos=candidate
				if is_zero_approx(cost):break
		if not pos.is_equal_approx(anchor):flip=pos.y>foot.y
	marks.rect = Rect2(pos,_size)
	marks.label = label
	marks.foot = foot
	marks.flip = flip
	marks.combined = foot.is_equal_approx(selected)
	return marks

func paint(canvas: Node2D, marks: Dictionary) -> void:
	var selected: Vector2 = marks.selected
	if marks.has("rect"):
		var box: Rect2 = marks.rect
		var foot: Vector2 = marks.foot
		var tint := MINT if marks.combined else GOLD
		_plate.border_color = tint
		var edge := Vector2(clampf(foot.x,box.position.x+12,box.end.x-12),box.position.y if marks.flip else box.end.y)
		if foot.y>box.position.y and foot.y<box.end.y and not box.has_point(foot):
			edge = Vector2(box.position.x if foot.x<box.position.x else box.end.x,box.get_center().y)
		var tip := edge+edge.direction_to(foot)*16
		canvas.draw_line(edge,tip,INK,7,true)
		canvas.draw_line(edge,tip,tint,3,true)
		canvas.draw_style_box(_plate,box)
		var diamond := PackedVector2Array([tip+Vector2.UP*11,tip+Vector2.RIGHT*8,tip+Vector2.DOWN*11,tip+Vector2.LEFT*8])
		canvas.draw_colored_polygon(diamond,GOLD)
		diamond.append(diamond[0])
		canvas.draw_polyline(diamond,INK,3,true)
		canvas.draw_circle(tip,3,INK,true,-1,true)
		var font := ThemeDB.fallback_font
		canvas.draw_string(font,box.position+Vector2(0,5+font.get_ascent(_points)),marks.label,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,_points,Color("#fff5de"))
	if selected.is_finite() and not marks.get("combined",false):
		var tip := selected-Vector2(0,25)
		var arrow := PackedVector2Array([tip+Vector2(-12,-10),tip,tip+Vector2(12,-10)])
		canvas.draw_polyline(arrow,INK,10,true)
		canvas.draw_polyline(arrow,MINT,6,true)
		canvas.draw_polyline(arrow,Color.WHITE,2,true)
