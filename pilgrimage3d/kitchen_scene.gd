extends Node3D
## Presentation only. The stove and Harold's table own supplies and awards.
const State = preload("res://core/state.gd")
const Works = preload("res://craft/workshop.gd")
const Book = preload("res://craft/book.gd")
const Kitchen = preload("res://kitchen/kitchen.gd")
const Batch = preload("res://pilgrimage3d/prop_batch.gd")
const POT := Vector3(0.09,1.16,0.055)

const Motion = preload("res://pilgrimage3d/kitchen_motion.gd")
const RIGHT := Vector3(0.707107,0,-0.707107)
const UP := Vector3.UP
const SIDE := [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
const SURFACE := 0.823
var focus := Vector2.ZERO
var _board: MeshInstance3D
var _plate: MeshInstance3D
var _broth: MeshInstance3D
var _spoon: MeshInstance3D
var _steam := ImmediateMesh.new()
var _mist := StandardMaterial3D.new()
var _ingredients: Array[MeshInstance3D] = []
var _pot := POT
var _pivot := Vector3.ZERO
var _time := 0.0
var _age := 0.0
var _dish := ""
var _served := ""
var _step := -1
var _batch := 0
var _station_id := 0
var _frame := -1
var _still := false

static func _station(s: State,route: String) -> Variant:
	if not s or s.hp<=0.0 or route.is_empty(): return null
	if route=="kitchen:table":
		return Works.station_key(s,"stove")
	var parts := route.split(":")
	if parts.size() not in [3,5] or parts[0]!="craft": return null
	if parts[1]=="recipe":
		if Book.RECIPES.get(parts[2],{}).get("station","")!="stove": return null
	elif parts[1]!="recipes" or parts[2]!="stove":
		return null
	if parts.size()==5:
		if not parts[3].is_valid_int() or not parts[4].is_valid_int(): return null
		return Works.station_key(s,"stove",Vector2i(int(parts[3]),int(parts[4])))
	return Works.station_key(s,"stove")

static func active(s: State,route: String) -> bool:
	return _station(s,route)!=null

func _init() -> void:
	name = "Hearthside"
	hide()

func _part(label: String, surface: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = surface
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part

func _build() -> void:
	_board = _part("SpruceShelf",Motion.mesh("board"))
	_broth = _part("Simmer",Motion.mesh("broth"))
	_spoon = _part("BrassPaddle",Motion.mesh("stirrer"))
	_plate = _part("Ready",null)
	_plate.hide()
	for i in 3:
		_ingredients.append(_part("Portion%d"%i,null))
	_mist.vertex_color_use_as_albedo = true
	_mist.vertex_color_is_srgb = true
	_mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mist.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_part("Vapour",_steam)

func _arrange(s: State,world: RefCounted,tile: Vector2i,constructed: bool) -> void:
	var raised: bool = constructed and "floor" in s.blocks.get(tile,[])
	focus = Vector2(tile)
	position = Vector3(tile.x,0.07 if raised else 0.0,tile.y)
	var turn := int(s.craft.get("rot",{}).get(tile,0)) if constructed else 0
	var angle := -turn*PI/2
	_pot = POT.rotated(UP,angle)
	_pivot = _pot + Vector3(-0.24,0,0.121).rotated(UP,angle)
	_broth.position = _pot
	# The fold-out leaf clears walls, the cook and adjacent stations.
	var best := -1.0
	var offset := Vector2.ZERO
	for d: Vector2i in SIDE:
		var p := tile+d
		if world.tile(p).solid or (constructed and s.blocks.has(p) and s.blocks[p]!=["floor"]):
			continue
		var dist := Vector2(p).distance_to(s.pos)
		if dist<0.75: continue
		var score := minf(2.0,dist)+float(d.x+d.y)*0.18
		if score>best:
			best = score
			offset = Vector2(d)
	_board.position = Vector3(offset.x*0.96,SURFACE,offset.y*0.93)
	_board.visible = best>=0.0
	_station_id = hash([s.get_instance_id(),s.mode,s.place,tile,turn,raised])
	_dish = ""
	_served = ""
	_batch = s.craft.finished
	_step = -1
	_time = 0.0
	_age = 0.0
	_frame = -1

func _mix(s: State,route: String) -> void:
	var pot: Dictionary = s.flags.get("kitchen",{}).get("pot",{}) if route=="kitchen:table" else {}
	var id := route.get_slice(":",2) if route.begins_with("craft:recipe:") else ""
	var step := -1
	if not pot.is_empty():
		id = Kitchen.DISH[pot.region]
		step = int(pot.steps)*2 + int(pot.extra)
	# A preview only becomes a plated meal after the committed order.
	var finished := int(s.craft.finished)
	if finished!=_batch and _dish!="" and id=="":
		_served = _dish
		_plate.mesh = preload("res://pilgrimage3d/kitchen_dishes.gd").make(_served)
		_age = 0.0
	_batch = finished
	if id==_dish and step==_step and _frame>=0: return
	if id!="": _served = ""
	_dish = id
	_step = step
	_age = 0.0
	var inputs: Array = []
	var recipe := _served if _served!="" else id
	if Kitchen.DISH.has(recipe):
		inputs = Kitchen.COST[Kitchen.DISH.find(recipe)].keys()
	elif recipe!="":
		for ingredient: Array in Book.RECIPES[recipe].cost:
			inputs.append(ingredient[0])
	if inputs.is_empty(): inputs = ["carrot","herb","egg"]
	for i: int in _ingredients.size():
		_ingredients[i].mesh = Motion.mesh(inputs[i%inputs.size()])

func sync(s: State,world: RefCounted,route: String,dt: float,reduced: bool) -> void:
	var key: Variant = _station(s,route)
	if key == null:
		hide()
		return
	if not _board: _build()
	var made := key is Vector2i
	var tile: Vector2i = key if made else world.lookup("stove").p
	var turn := int(s.craft.get("rot",{}).get(tile,0)) if made else 0
	var raised: bool = made and "floor" in s.blocks.get(tile,[])
	if not visible or hash([s.get_instance_id(),s.mode,s.place,tile,turn,raised])!=_station_id:
		_arrange(s,world,tile,made)
	show()
	_mix(s,route)
	if not reduced:
		_time += clampf(dt,0.0,0.1)
		_age += clampf(dt,0.0,0.1)
	var t := 0.0 if reduced else _time
	var complete := not _served.is_empty()
	var ready := complete and (reduced or _age>=0.83)
	_plate.visible = ready
	_spoon.visible = not ready or _board.visible
	var destination := _board.position+UP*0.019 if _board.visible else _pot+UP*0.024
	_plate.position = destination
	if ready and not reduced:
		var progress := smoothstep(0.83,1.14,_age)
		_plate.position = (_pot+UP*0.35).lerp(destination,progress)+UP*0.22*sin(PI*progress)
		_plate.scale = Vector3.ONE*lerpf(0.7,1.0,progress)
	else:
		_plate.scale = Vector3.ONE
	var stroke := 0.0 if reduced else sin(t*4.1)
	var boost := 0.0 if reduced or (_dish=="" and not complete) else 1.0-smoothstep(0.0,1.0,_age)
	_broth.rotation.y = t*0.7+0.13*stroke
	_spoon.position = _pivot
	_spoon.rotation = Vector3(stroke*0.21,-turn*PI/2+0.49*stroke,boost*0.35+stroke*0.18)
	for i: int in _ingredients.size():
		var piece := _ingredients[i]
		var a := float(i-1)
		var start := _board.position+Vector3(0.17*a,0.096,0.081*cos(i*3.01))
		var dropping := not reduced and (_dish!="" or complete)
		var travel := clampf((_age-0.115*i)/0.55,0,1) if dropping else 0.0
		piece.visible = _board.visible and not ready and travel<1.0
		if not piece.visible: continue
		var end := _pot+Vector3(0.074*a,0,0)
		piece.position = start.lerp(end,travel)+UP*(2.72*travel*(1-travel))
		piece.rotation = Vector3(0.08+travel*TAU,a*1.09+travel*1.5,0.2+travel*PI)
		piece.scale = Vector3.ONE*(1.15-smoothstep(0.83,1.0,travel))
	var frame := floori(t*24.0)
	if _frame!=frame or _still!=reduced:
		_frame = frame
		_still = reduced
		_simmer(t,boost,ready)

func _vertex(point: Vector3, color: Color) -> void:
	_steam.surface_set_color(color)
	_steam.surface_add_vertex(point)

func _ribbon(a: Vector3,b: Vector3,u: Vector3,v: Vector3,tint: Color,end: Color) -> void:
	_vertex(a-u,tint)
	_vertex(a+u,tint)
	_vertex(b+v,end)
	_vertex(b+v,end)
	_vertex(b-v,end)
	_vertex(a-u,tint)

func _simmer(t: float,boost: float,ready: bool) -> void:
	_steam.clear_surfaces()
	_steam.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_mist)
	for i in (5 if ready else 3):
		var p := _pot if i<3 else _plate.position+UP*0.15
		var heat := 1.0+boost*0.33 if i<3 else 0.54
		var seed_angle := 2.2*i
		var from := p+Vector3(0.127*cos(seed_angle),0.027,0.097*sin(seed_angle))
		var half := RIGHT*0.009
		var color := Color("#fffbea00")
		for j in range(1,10):
			var ratio := j/9.0
			var rise := ratio*heat
			var pulse := sin(seed_angle+5.7*ratio-t*3.3)
			var next := p + Vector3(0.127*cos(seed_angle),0.027+rise*0.81,0.097*sin(seed_angle)) + RIGHT*(rise*(0.144*pulse-0.135))
			var width := RIGHT*heat*(0.015+0.042*ratio)*(1.0+0.34*pulse)
			var end := Color("#fffbea")
			end.a = 0.41*heat*(1.0-ratio)*smoothstep(0,0.25,ratio)
			_ribbon(from,next,half,width,color,end)
			from = next
			color = end
			half = width
	for i in 13:
		var phase := fposmod(t*(1.38+float(i%4)*0.1)+i*0.638,1.0)
		var u := 0.20+float(i%3)*0.017
		var center := _pot+Vector3(u*cos(i*3.4),0.015+phase*phase*0.073,u*sin(i*3.4))
		var edge := RIGHT*0.024*sin(phase*PI)
		var tint := Color("#ffefab")
		tint.a = 1.0-phase
		_ribbon(center-UP*0.011,center+UP*0.011,edge,edge*0.68,tint,tint)
	_steam.surface_end()
