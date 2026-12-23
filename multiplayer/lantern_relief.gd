extends SubViewport
## A fixed camera over the received 9 x 9 survey. No world, record, or simulation.
const Geometry = preload("res://pilgrimage3d/figure_mesh.gd")
const Spirit = preload("res://pilgrimage3d/ally.gd")
const SLOPE := 0.61
const SPAN := Vector2(19.6,13.6)
const TILES := 5
const SIDE := 9
const LIMIT := 8
var camera := Camera3D.new()
var terrain: Array[MultiMesh] = []
var pilgrim := MeshInstance3D.new()
var lantern := Spirit.new()
var foes := MultiMesh.new()
var _aura := OmniLight3D.new()
var _cells := PackedByteArray()
var _last_pose := []

func _init() -> void:
	name = "LanternRelief"
	own_world_3d = true
	transparent_bg = true
	gui_disable_input = true
	handle_input_locally = false
	positional_shadow_atlas_size = 0
	render_target_update_mode = UPDATE_DISABLED
	msaa_3d = Viewport.MSAA_DISABLED if OS.has_feature("mobile") else Viewport.MSAA_2X

func _ready() -> void:
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = SPAN.x / sqrt(2.0)
	camera.far = 42
	camera.current = true
	var run := sqrt((1.0-SLOPE*SLOPE)*0.5)
	camera.look_at_from_position(Vector3(run,SLOPE,run)*20.0,Vector3.ZERO)
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("#b6daee")
	sky.ambient_light_energy = 0.62
	camera.environment = sky
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46,-28,0)
	sun.light_color = Color("#ffeac6")
	sun.light_energy = 1.28
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-18,142,0)
	rim.light_color = Color("#65dfff")
	rim.light_energy = 1.25
	add_child(rim)
	_aura.light_color = Color("#59edff")
	_aura.light_energy = 1.25
	_aura.omni_range = 2.45
	add_child(_aura)
	var plinth := MeshInstance3D.new()
	plinth.mesh = _plinth()
	plinth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plinth)
	for id in TILES:
		terrain.append(_batch(_tile(id),SIDE*SIDE))
	pilgrim.mesh = _pilgrim()
	pilgrim.rotation.y = PI/4
	pilgrim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pilgrim)
	add_child(lantern)
	_bind_batch(foes,_threat(),LIMIT)

func _batch(mesh: Mesh, capacity: int) -> MultiMesh:
	var batch := MultiMesh.new()
	_bind_batch(batch,mesh,capacity)
	return batch

func _bind_batch(batch: MultiMesh, mesh: Mesh, capacity: int) -> void:
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = capacity
	batch.visible_instance_count = 0
	var instances := MultiMeshInstance3D.new()
	instances.multimesh = batch
	instances.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instances)

func _lay(cells: PackedByteArray) -> void:
	var next := PackedInt32Array()
	next.resize(TILES)
	for i in SIDE*SIDE:
		var id := cells[i]
		var at := Vector3(i%SIDE-4,0,floori(float(i)/SIDE)-4)
		terrain[id].set_instance_transform(next[id],Transform3D(Basis.IDENTITY,at))
		next[id] += 1
	for id in TILES:
		terrain[id].visible_instance_count = next[id]
	_cells = cells.duplicate()

func show_survey(data: Dictionary, unit: float) -> void:
	# Bounded texture resolution, even on a large Retina display. Do not
	# repaint an idle link or rebuild terrain for ordinary actor updates.
	var width := clampi(ceili(unit*SPAN.x*1.35),256,1024)
	var target := Vector2i(width,roundi(width*SPAN.y/SPAN.x))
	var changed: bool = size!=target or _cells!=data.cells
	if size!=target: size = target
	if _cells!=data.cells: _lay(data.cells)
	var pose := [data.pilot,data.spirit,data.threats,data.cooldown==0]
	if pose!=_last_pose:
		_last_pose = pose.duplicate(true)
		pilgrim.position = Vector3(data.pilot.x,0,data.pilot.y)
		# The survey carries no facing, wind-up, or attack state. Keep both
		# figures facing the viewer like game pieces. Only mend is known.
		lantern.present(data.spirit,Vector2.ONE,0,false,true,0,false,data.cooldown==0)
		_aura.position = lantern.position+Vector3.UP*0.93
		var count: int = data.threats.size()
		for i in count:
			var p: Vector2 = data.threats[i]
			foes.set_instance_transform(i,Transform3D(Basis(Vector3.UP,PI/4),Vector3(p.x,0,p.y)))
		foes.visible_instance_count = count
		changed = true
	if changed: render_target_update_mode = UPDATE_ONCE

static func _plinth() -> ArrayMesh:
	var g := Geometry.new()
	g.box(Vector3(0,-0.38,0),Vector3(9.12,0.16,9.12),"0a2637")
	g.box(Vector3(0,-0.282,0),Vector3(9.19,0.048,9.19),"69bfc0")
	g.box(Vector3(0,-0.19,0),Vector3(9.17,0.14,9.17),"153344")
	g.box(Vector3(0,-0.107,0),Vector3(9.12,0.03,9.12),"c69b53")
	g.box(Vector3(0,-0.081,0),Vector3(9.01,0.026,9.01),"102835")
	for x in [-1,1]:
		for z in [-1,1]:
			var corner := Vector3(4.48*x,-0.238,4.48*z)
			g.box(corner,Vector3(0.29,0.435,0.29),"eac071")
			g.box(corner+Vector3.UP*0.23,Vector3(0.18,0.055,0.18),"a5ffff")
	return g.finish()

static func _tile(id: int) -> ArrayMesh:
	var g := Geometry.new()
	var slab := Vector3(0,-0.04,0)
	match id:
		0:
			# A bevel around each plain flagstone keeps walkable cells distinct.
			g.box(slab,Vector3(0.981,0.066,0.981),"407580")
			g.box(Vector3(0,-0.002,0),Vector3(0.944,0.01,0.944),"22515c")
		1:
			g.box(Vector3(0,0.195,0),Vector3(0.965,0.52,0.965),"243b56")
			g.box(Vector3(0,0.45,0),Vector3(0.982,0.06,0.982),"83d3de")
			g.box(Vector3(0,0.51,0),Vector3(0.949,0.072,0.949),"507990")
			for x in [-1,1]:
				g.box(Vector3(x*0.23,0.58,0),Vector3(0.418,0.075,0.866),"82a7b4")
		2:
			g.box(slab,Vector3(0.997,0.033,0.997),"1366a3")
			for i in 3:
				var wave := Vector3(0.2*(i-1),-0.019,0.2*(i-1))
				g.box(wave,Vector3(0.63 if i==1 else 0.31,0.017,0.041),"68d5f7",Vector3(0,PI/4,0))
		3:
			g.box(slab,Vector3(0.99,0.06,0.99),"554f45")
			for x in [-1,1]:
				for z in [-1,1]:
					g.box(Vector3(x*0.247,-0.002,z*0.247),Vector3(0.467,0.024,0.467),
						"ba955b" if x==z else "a98653")
		4:
			g.box(slab,Vector3(0.98,0.08,0.98),"96374c")
			for angle in [0,PI/2]:
				g.box(Vector3(0,0.013,0),Vector3(0.92,0.023,0.092),"ff9850",Vector3(0,angle,0))
	return g.finish()

static func _pilgrim() -> ArrayMesh:
	# A gold hooded pawn, not an inferred outfit from the host's record.
	var g := Geometry.new()
	g.rod(Vector3.UP*0.018,Vector3.UP*0.08,0.39,0.34,"482918",12)
	g.rod(Vector3.UP*0.077,Vector3.UP*0.124,0.35,0.35,"ffe696",12)
	g.loft([[0.12,0.31,0.23,0,0],[0.48,0.22,0.18,0,0],[0.69,0.28,0.21,0,0]],
		Color("#bd601f"),10)
	g.oval(Vector3(0,0.68,0),Vector3(0.315,0.143,0.25),"ffd46b",10)
	g.oval(Vector3(0,0.903,0),Vector3(0.249,0.286,0.245),"ffba36",10)
	g.oval(Vector3(0,0.92,0.155),Vector3(0.185,0.188,0.134),"3b241c")
	g.oval(Vector3(0,0.952,0.263),Vector3(0.12,0.036,0.04),"ffeda6")
	g.rod(Vector3(0.35,0.1,0.095),Vector3(0.35,1.17,0.095),0.03,0.04,"ffc764")
	g.oval(Vector3(0.35,1.2,0.095),Vector3(0.081,0.11,0.081),"fff9ca")
	return g.finish()

static func _threat() -> ArrayMesh:
	var g := Geometry.new()
	g.rod(Vector3.UP*0.012,Vector3.UP*0.063,0.31,0.27,"6a172e",8)
	g.loft([[0.08,0.024,0.024,0,0],[0.48,0.32,0.24,0,0],[0.69,0.08,0.09,0,0]],
		Color("#ed344a"),6)
	for x in [-1,1]:
		g.rod(Vector3(x*0.149,0.48,0),Vector3(x*0.307,0.831,0),0.116,0.007,"ff6747")
	g.oval(Vector3(0,0.494,0.18),Vector3(0.177,0.105,0.094),"44152e")
	g.oval(Vector3(0,0.527,0.249),Vector3(0.069,0.052,0.05),"ffe59c")
	return g.finish()
