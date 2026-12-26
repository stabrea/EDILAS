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
const SETTLE := 0.39
const STAGGER := 0.043
const LIFE := AIR+BOUNCE+SETTLE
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
	var toward := Vector3(event.direction.x,0,event.direction.y)
	var across := toward.cross(UP)
	var yaw:=atan2(-toward.z,toward.x)
	var wood: bool = event.kind=="tree"
	var bed: bool = event.kind=="garden"
	var delay := Timber.FALL_SECONDS*0.78 if event.felling else 0.0
	for i: int in ids.size():
		var offset := i-(ids.size()-1)*0.5
		var source := root + across*offset*.074 + UP*(.58 if wood else .37)
		var landing := root + across*offset*(.32 if wood else .16)
		landing += toward*((.64 if wood else .18)-.14*(i%2))
		# Stop just before a wall, water, or a neighboring solid cell.
		# Keep soil, planks and garden beds at their rendered heights.
		var last:=root
		var margin:=.15 if wood else .13
		for t:int in range(1,11):
			var sample:=root.lerp(landing,t*.1)
			# A free centre alone can leave the end of a splinter
			# embedded in a wall. Test the whole fragment footprint.
			var a:=Vector2i(roundi(sample.x-margin),roundi(sample.z-margin))
			var b:=Vector2i(roundi(sample.x+margin),roundi(sample.z+margin))
			if _obstructed(s,event.p,a,b):break
			last=sample
		landing=last
		var tile:=Vector2i(roundi(last.x),roundi(last.z))
		var layers:Array=s.blocks.get(tile,[]) if s.mode=="field" else []
		landing.y=.163 if "garden" in layers or (bed and tile==event.p) else .076 if "floor" in layers or "bridge" in layers else .022
		if _items.size()>=MAX_MODELS: _items.pop_front()
		_items.append({"id":ids[i],"event":event,"at":event.time+delay+i*STAGGER,
			"start":source,"land":landing,"arc":0.49+0.11*((i*2+1)%3),"spin":yaw+(offset*.15 if wood else i*2.21-.13),
			"lean":-1.0 if i%2 else 1.0})

static func _obstructed(s:State,origin:Vector2i,a:Vector2i,b:Vector2i)->bool:
	for x:int in range(a.x,b.x+1):
		for y:int in range(a.y,b.y+1):
			var tile:=Vector2i(x,y)
			if tile!=origin and s.blocked(tile):return true
	return false

func _draw_piece(_s: State,piece: Dictionary,age: float,reduced: bool) -> void:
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
	# The inventory already owns the award. Only impact fragments and
	# crop flecks remain at the source, never a second pickup or magnet.
	var fade:=0. if reduced else smoothstep(AIR+BOUNCE,LIFE,age)
	var amount:=maxf(.02,1.-fade)
	var foot: Vector3 = piece.land
	var from: Vector3 = piece.start
	var profile:=Vector3(.47,.28,.29) if piece.id=="wood" else Vector3.ONE*.58
	var radius:float=-mesh.get_aabb().position.y*profile.y*amount
	var point:=from.lerp(foot+UP*radius,air)+UP*lift
	var yaw: float = piece.spin+(1.0-air)*piece.lean*2.3
	var tilt: float = piece.lean*((1.0-air)*3.8+sin(PI*bounce)*0.19)
	node.transform = Transform3D(Basis.from_euler(Vector3(tilt,yaw,0.0)).scaled_local(profile*amount),point)
	if fade<.95:
		var shade := Vector3(point.x,foot.y,point.z)
		_disk(shade,(.127 if piece.id=="wood" else .089)*amount,0.41*clampf(1.16-point.y+foot.y,0,1))
	if reduced: return
	if bounce>0 and bounce<1 and piece.id in ["stone","ore","crystal","essence"]:
		var shine := sin(PI*bounce)
		_star(foot+UP*0.152+_right*0.112,shine*0.117,GOLD)
		_star(foot+UP*0.214-_right*0.128,shine*0.067,Color.WHITE)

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
