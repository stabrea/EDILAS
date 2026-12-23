extends Node3D
## Short-lived 3D feedback for inventory receipts. The game clock also pauses
## these arcs. A receipt contains data only and can never grant items.
const State = preload("res://core/state.gd")
const Harvest = preload("res://journey/nodes.gd")
const Timber = preload("res://journey/timber.gd")
const Meshes = preload("res://pilgrimage3d/haul_mesh.gd")
const UP := Vector3.UP
const MAX_MODELS := 12
const GOLD := Color("#ffda80")
const SHADE := Color("#180d1f")
const AIR := 0.46
const BOUNCE := 0.15
const RETURN := 0.39
const STAGGER := 0.043
const LIFE := AIR+BOUNCE+RETURN
var _stock: Array[MeshInstance3D] = []
var _used := 0
var _items: Array[Dictionary] = []
var _owner_id := 0
var _ink := ImmediateMesh.new()
var _painting := false
var _right := Vector3.RIGHT
var _high := UP

func _init() -> void:
	var brush := StandardMaterial3D.new()
	brush.vertex_color_use_as_albedo = true
	brush.vertex_color_is_srgb = true
	brush.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	brush.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	brush.cull_mode = BaseMaterial3D.CULL_DISABLED
	brush.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var layer := MeshInstance3D.new()
	layer.name = "Landing"
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.mesh = _ink
	layer.material_override = brush
	add_child(layer)

func sync(s: State, reduced: bool, camera: Camera3D) -> void:
	if _owner_id!=s.get_instance_id():
		_items.clear()
		_owner_id = s.get_instance_id()
	if _items.is_empty() and _used==0 and not _painting and not s.has_meta(Harvest.HAUL):
		return
	_right = camera.global_basis.x
	_high = camera.global_basis.y
	if s.has_meta(Harvest.HAUL):
		for event: Dictionary in s.get_meta(Harvest.HAUL):
			if _local(s,event):
				_burst(s,event)
		s.remove_meta(Harvest.HAUL)
	_used = 0
	if _painting:
		_ink.clear_surfaces()
		_painting = false
	var i := 0
	while i<_items.size():
		var piece := _items[i]
		var age: float = s.elapsed-piece.at
		if age>=LIFE or not _local(s,piece.event):
			_items.remove_at(i)
			continue
		if age>=0: _draw_piece(s,piece,age,reduced)
		i+=1
	if _painting:
		_ink.surface_end()
	for j: int in range(_used,_stock.size()):
		_stock[j].hide()

func _local(s: State, event: Dictionary) -> bool:
	return s.mode==event.mode and s.place==event.place and s.floor_no==event.floor and s.day==event.day and s.pos.distance_squared_to(Vector2(event.p))<36.0

func _burst(s: State,event: Dictionary) -> void:
	var ids: Array[String] = []
	var goods: Dictionary = event.items
	# Retain rare by-products even when a high yield would fill the pool.
	for round_no: int in 4:
		for item: String in goods:
			if item not in Meshes.KINDS or int(goods[item])<=round_no:
				continue
			ids.append("mushroom" if item=="herb" and event.kind=="mushroom" else item)
			if ids.size()>=5: break
		if ids.size()>=5: break
	var root := Vector3(event.p.x,0,event.p.y)
	var toward := Vector3(_high.x,0,_high.z).normalized()*-1.0
	if toward.is_zero_approx(): toward = Vector3.BACK
	var wood: bool = event.kind=="tree"
	var bed: bool = event.kind=="garden"
	var delay := Timber.FALL_SECONDS*0.78 if wood and s.has_meta(Timber.ACTION) else 0.0
	for i: int in ids.size():
		var offset := i-(ids.size()-1)*0.5
		var source := root + _right*offset*0.088 + UP*(0.58 if wood else 0.37)
		var scatter := _right*offset*(0.475 if wood else 0.35)
		var landing := root + scatter + toward*((0.69 if wood else 0.15)-0.18*(i%2))
		# A garden bed stands above the terrain. Keep smaller crops on the
		# soil and do not land a stray piece on the other side of a wall.
		var cell := Vector2i(roundi(landing.x),roundi(landing.z))
		if cell!=event.p and s.blocked(cell):
			landing = root.lerp(landing,0.48)
			cell = Vector2i(roundi(landing.x),roundi(landing.z))
		landing.y = 0.163 if bed and cell==event.p else 0.022
		if _items.size()>=MAX_MODELS: _items.pop_front()
		_items.append({"id":ids[i],"event":event,"at":event.time+delay+i*STAGGER,
			"start":source,"land":landing,"arc":0.49+0.11*((i*2+1)%3),"spin":i*2.21-0.13,
			"lean":-1.0 if i%2 else 1.0})

func _draw_piece(s: State,piece: Dictionary,age: float,reduced: bool) -> void:
	if _used==_stock.size():
		var model := MeshInstance3D.new()
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stock.append(model)
		add_child(model)
	var node := _stock[_used]
	_used+=1
	var mesh := Meshes.item(piece.id)
	if node.mesh!=mesh: node.mesh = mesh
	node.show()
	var air := 1.0 if reduced else minf(age/AIR,1.0)
	var bounce := 0.0 if reduced else clampf((age-AIR)/BOUNCE,0,1)
	var lift: float = piece.arc*4.0*air*(1.0-air)+0.094*4.0*bounce*(1.0-bounce)
	var take := 0.0 if reduced else smoothstep(AIR+BOUNCE,LIFE,age)
	var foot: Vector3 = piece.land
	var to := Vector3(s.pos.x,1.04,s.pos.y)-_right*0.11
	var from: Vector3 = piece.start
	var radius := -mesh.get_aabb().position.y
	var point := from.lerp(foot+UP*radius,air)+UP*lift
	point = point.lerp(to,take)+UP*0.41*4.0*take*(1.0-take)
	var amount := maxf(0.02,1.0-smoothstep(0.45,1.0,take))
	var yaw: float = piece.spin+(1.0-air)*piece.lean*2.3
	var tilt: float = piece.lean*((1.0-air)*3.8+sin(PI*bounce)*0.19)
	node.transform = Transform3D(Basis.from_euler(Vector3(tilt,yaw,0.0)).scaled(Vector3.ONE*amount),point)
	if take<0.66:
		var shade := Vector3(point.x,foot.y,point.z)
		_disk(shade,(0.25 if piece.id=="wood" else 0.156)*amount,0.41*clampf(1.16-point.y+foot.y,0,1))
	if reduced: return
	if bounce>0 and bounce<1:
		var shine := sin(PI*bounce)
		_star(foot+UP*0.152+_right*0.112,shine*0.117,GOLD)
		_star(foot+UP*0.214-_right*0.128,shine*0.067,Color.WHITE)
	if take>0.55:
		_star(to+UP*(take-0.55)*0.31,sin(PI*(take-0.55)/0.45)*0.088,GOLD)

func _triangle(a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
	if not _painting:
		_ink.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		_painting = true
	_ink.surface_set_color(tint)
	_ink.surface_add_vertex(a)
	_ink.surface_add_vertex(b)
	_ink.surface_add_vertex(c)

func _disk(p: Vector3,r: float,alpha: float) -> void:
	if alpha<=0.0: return
	var prev := p+Vector3.RIGHT*r
	for i: int in range(1,9):
		var a := i*PI*0.25
		var next := p+Vector3(cos(a),0,sin(a))*r
		_triangle(p,prev,next,Color(SHADE,alpha))
		prev = next

func _star(p: Vector3,extent: float,ink: Color) -> void:
	for v: Vector3 in [_high,-_high,_right*0.72,-_right*0.72]:
		var side := (_right if absf(v.dot(_high))>0.5 else _high)*extent*0.21
		_triangle(p-side,p+v*extent,p+side,ink)
