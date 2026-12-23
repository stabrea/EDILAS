extends Control
## The guest sees only the host's local survey. No input belongs to this view.
const Relief = preload("res://multiplayer/lantern_relief.gd")
const FLOOR := [Color("#22515c"),Color("#83acba"),Color("#1366a3"),Color("#ad8858"),Color("#96374c")]
const GOLD := Color("#ffdc99")
const ICE := Color("#8eeff0")
const CORAL := Color("#ff816b")
const INK := Color("#071823")
var packet := {}
var relief: Relief
var _reduced := false
var _contrast := false
var _scale := 1.0
var _unit := 1.0
var _font_size := 14
var _halo := GradientTexture2D.new()

func _init() -> void:
	custom_minimum_size = Vector2(248,180)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR
	clip_contents = true
	accessibility_name = "Lantern survey"
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5,0.5)
	_halo.fill_to = Vector2(1,0.5)
	_halo.gradient = Gradient.new()
	_halo.gradient.colors = PackedColorArray([Color("#206570"),INK])
	resized.connect(_refresh)

func _ready() -> void:
	_refresh()

func configure(reduced: bool, high_contrast: bool, text_scale: float = 1.0) -> void:
	_reduced = reduced
	_contrast = high_contrast
	_scale = clampf(text_scale,1.0,2.0)
	_refresh()

func sync(data: Dictionary) -> void:
	if packet==data: return
	# The link validates packets before delivery. Keep a snapshot so a caller
	# reusing a dictionary cannot leave an old view alive on pause.
	packet = data.duplicate(true)
	if packet.is_empty() or packet.get("paused",true):
		accessibility_description = "Host paused" if packet else "Waiting for a signal"
	else:
		accessibility_description = "Pilgrim %d percent. %s. Enemies %d. You control the lantern." % [
			packet.hp,_mend(),packet.threats.size()]
	_refresh()

func _refresh() -> void:
	if not is_node_ready(): return
	_font_size = clampi(floori(minf(size.x/14.8,size.y/8.6)),11,roundi(17*_scale))
	var reserve := 2.0*(_font_size+clampf(size.y*0.045,6,21))
	_unit = maxf(1.0,minf(size.x/Relief.SPAN.x,(size.y-reserve)/Relief.SPAN.y))
	var live: bool = not packet.is_empty() and not packet.get("paused",true)
	if not live or _reduced or _unit<7.0 or get_viewport().disable_3d:
		if relief:
			relief.queue_free()
			relief = null
	else:
		if not relief:
			relief = Relief.new()
			add_child(relief)
		relief.show_survey(packet,_unit)
	queue_redraw()

static func _point(p: Vector2, center: Vector2, scale_px: float) -> Vector2:
	return center + Vector2(p.x-p.y,(p.x+p.y)*Relief.SLOPE)*scale_px

func _mend() -> String:
	return "Mend ready" if packet.cooldown==0 else "Mend %ds"%packet.cooldown

func _caption(label: String, baseline: float, color: Color, direction: HorizontalAlignment) -> void:
	var font := get_theme_default_font()
	var inset := _caption_inset()
	var width := size.x-2*inset
	var limit := width if direction==HORIZONTAL_ALIGNMENT_CENTER else width*0.48
	var measured := font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,_font_size).x
	var px := _font_size if measured<=limit else maxi(9,floori(_font_size*limit/measured))
	draw_string(font,Vector2(inset,baseline),label,direction,width,px,color)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color.BLACK if _contrast else INK)
	var center := size*0.5
	if packet.is_empty() or packet.get("paused",true):
		_caption("Host paused" if packet else "Waiting for a signal",center.y+5,GOLD,HORIZONTAL_ALIGNMENT_CENTER)
		return
	var span := Relief.SPAN*_unit
	var board := Rect2(center-span*0.5,span)
	if not _contrast:
		draw_texture_rect(_halo,board.grow(_unit*0.5),false)
	if relief:
		draw_texture_rect(relief.get_texture(),board,false)
	else:
		_flat(center)
	_marks(center)
	_status()

func _caption_inset() -> float:
	return clampf(size.x*0.03,5,19) + (_font_size if size.x>=265 else 0)

func _status() -> void:
	var inset := _caption_inset()
	var top := floorf(_font_size+clampf(size.y*0.016,2,10))
	var bottom := size.y-floorf(clampf(size.y*0.023,5,14))
	var narrow := size.x<218
	var host := "HP %d%%" if narrow else "Pilgrim %d%%"
	var guest := "You" if narrow else "You · Lantern"
	_caption(host % packet.hp,top,GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	_caption(_mend(),top,ICE,HORIZONTAL_ALIGNMENT_RIGHT)
	_caption("Enemies %d"%packet.threats.size(),bottom,CORAL,HORIZONTAL_ALIGNMENT_LEFT)
	_caption(guest,bottom,ICE,HORIZONTAL_ALIGNMENT_RIGHT)
	if size.x>=265:
		var r := _font_size*0.295
		var x := inset-_font_size*0.64
		var y := bottom-_font_size*0.37
		draw_circle(Vector2(x,top-_font_size*0.37),r,GOLD,true,-1,true)
		draw_arc(Vector2(size.x-x,y),r*1.1,0.0,TAU,24,ICE,2.0,true)
		draw_colored_polygon(PackedVector2Array([Vector2(x-r,y-r),Vector2(x+r,y-r),Vector2(x,y+r)]),CORAL)
	if size.y>=175:
		var width := minf(size.x*0.34,9*_font_size)
		var bar := Rect2(inset,top+6,width,clampf(size.y/118,2,5))
		draw_rect(bar,Color("#344954"))
		bar.size.x *= float(packet.hp)/100.0
		if bar.size.x>0: draw_rect(bar,GOLD if packet.hp>25 else CORAL)
		if size.x>=360:
			var seam := Vector2(size.x*0.5,top-_font_size*0.39)
			var half := size.x*0.075
			for sign_x in [-1,1]:
				draw_line(seam+Vector2(sign_x*8,0),seam+Vector2(sign_x*half,0),Color(GOLD,0.36),1.0,true)
			draw_polyline(PackedVector2Array([seam+Vector2.UP*5,seam+Vector2.RIGHT*4,
				seam+Vector2.DOWN*5,seam+Vector2.LEFT*4,seam+Vector2.UP*5]),GOLD,1.35,true)

func _flat(center: Vector2) -> void:
	var cells: PackedByteArray = packet.cells
	var skew := PackedVector2Array([Vector2(0,-Relief.SLOPE),Vector2.RIGHT,Vector2(0,Relief.SLOPE),Vector2.LEFT])
	for lane in 17:
		for x in range(maxi(0,lane-8),mini(9,lane+1)):
			var y := lane-x
			var id := int(cells[x+y*9])
			var tile := _point(Vector2(x-4,y-4),center,_unit)
			var diamond := PackedVector2Array()
			for offset in skew:
				diamond.append(tile+offset*_unit*0.965)
			if id==1:
				draw_colored_polygon(diamond,FLOOR[id].darkened(0.35))
				for i in 4: diamond[i].y-=_unit*0.35
			draw_colored_polygon(diamond,FLOOR[id])
			if id==4:
				for slope in [-1,1]:
					var delta := Vector2(0.31,0.21*slope)*_unit
					draw_line(tile-delta,tile+delta,GOLD,1.4,true)
			elif id==2:
				draw_line(tile-Vector2(_unit*0.4,0),tile+Vector2(_unit*0.4,0),ICE,1.3,true)

func _marks(center: Vector2) -> void:
	# Ground marks survive occlusion by raised walls or overlapping figures.
	var lead := _point(packet.pilot,center,_unit)
	var ally := _point(packet.spirit,center,_unit)
	var radius := clampf(_unit*0.33,3.2,12.0)
	var line := 2.9 if _contrast else 1.8
	var ice := Color("#baffff") if _contrast else ICE
	var gold := Color("#ffec88") if _contrast else GOLD
	var coral := Color("#ff9e89") if _contrast else CORAL
	if lead.distance_to(ally)>radius*3.0:
		var end := (ally-lead).normalized()*radius*1.5
		draw_line(lead+end,ally-end,Color(INK,0.8),line+1.7,true)
		draw_line(lead+end,ally-end,Color(ice,0.9 if _contrast else 0.65),line,true)
	for foe: Vector2 in packet.threats:
		var spot := _point(foe,center,_unit)
		var r := radius*(0.75 if relief else 1.0)
		# If a foe is on top of a player, anchor its tip above the player
		# marks so contact never hides the enemy entirely.
		if minf(spot.distance_to(lead),spot.distance_to(ally)) < radius*2.2:
			spot.y -= radius*2.9
		var triangle := PackedVector2Array([spot+Vector2(-1,-0.32)*r,spot+Vector2(1,-0.32)*r,
			spot+Vector2(0,1.24)*r,spot+Vector2(-1,-0.32)*r])
		draw_polyline(triangle,INK,line+2.3,true)
		draw_colored_polygon(triangle.slice(0,3),coral)
	draw_circle(lead,radius+1.8,INK,true,-1,true)
	draw_circle(lead,radius,gold,true,-1,true)
	draw_arc(ally,radius*1.56,0.0,TAU,32,INK,line+2.6,true)
	draw_arc(ally,radius*1.56,0.0,TAU,32,ice,line,true)
	if not relief or _contrast:
		draw_circle(ally,radius*0.53,ice,true,-1,true)
