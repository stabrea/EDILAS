extends SceneTree
## Overland geometry, cache retention, seed agreement and camera parallax.
const State = preload("res://core/state.gd")
const Chase = preload("res://pilgrimage3d/trail_camera.gd")
const Land = preload("res://pilgrimage3d/landscape.gd")
const World = preload("res://world/world.gd")
var checks := 0
var errors := 0

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		if errors<8:printerr("FAIL landscape ",label)
		errors += 1

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func run() -> void:
	var s := State.new()
	s.flags.world_generation = 5
	var world := World.new()
	world.configure(s)
	s.tile_fn = world.tile
	var stage := Node3D.new()
	root.add_child(stage)
	var view := Camera3D.new()
	stage.add_child(view)
	view.far = 86.
	view.position = Vector3(0,2,4)
	var env := Environment.new()
	view.environment = env
	var boom := Chase.new()
	# The live field installs this shared material before the camera.
	Land.Ground._material(true)
	var cold := Time.get_ticks_usec()
	boom.atmosphere(true,stage,env,s)
	cold = Time.get_ticks_usec()-cold
	var hills := boom._vista as Land
	var resource := hills.mesh as ArrayMesh
	var face_count := resource.surface_get_array_index_len(0)/3
	expect(resource is ArrayMesh and resource.get_surface_count()==1,"single indexed ground")
	expect(resource.surface_get_array_len(0)<13000 and face_count<18000,"mobile geometry budget")
	expect(hills._sky.mesh is SphereMesh and hills._sky.mesh.radius<view.far,"sky fits far plane")
	expect(hills.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"shadow pass excluded")
	expect(hills._patches.size()==49 and hills.mesh.get_aabb().size.y>7.,"relief and bounded grid")
	expect(hills._paint.get_shader_parameter("fleck")==hills._air.get_shader_parameter("fleck"),"one shared noise texture")
	for x in [-86,10,28,98,190]:
		expect(is_equal_approx(hills._samples.get_noise_2d(x+117,-291),world.atlas._noise.get_noise_2d(x+117,-291)),"match Atlas base field")
	var west := hills._patches[Vector2i(-1,0)]
	var middle := hills._patches[Vector2i.ZERO]
	for i in Land.ROW:
		var a := i*Land.ROW+Land.ROW-1
		var b := i*Land.ROW
		expect(west.points[a]==middle.points[b] and west.colors[a]==middle.colors[b],"shared edge")
	var fixed := hills._patches[Vector2i(0,-2)].points[30]
	var nearby := (fixed+view.position)*.5
	var far_before := view.unproject_position(fixed)
	var near_before := view.unproject_position(nearby)
	s.pos.x += 2
	view.position.x += 2
	boom.atmosphere(true,stage,env,s)
	expect(hills.mesh==resource and hills.to_global(fixed)==fixed,"camera travel holds world points")
	var parallax := view.unproject_position(nearby).distance_to(near_before)
	expect(parallax>1.9*view.unproject_position(fixed).distance_to(far_before),"near geometry shifts faster")
	var clear := env.fog_depth_end
	s.minute = 30
	s.weather = "storm"
	boom.atmosphere(true,stage,env,s)
	expect(hills.mesh==resource and env.fog_depth_end<clear,"weather shortens visibility without rebuild")
	expect(hills._air.get_shader_parameter("sun")==0. and hills._paint.get_shader_parameter("wet")==1.,"night storm")
	s.pos = Vector2(-12.1,0)
	var strip := Time.get_ticks_usec()
	boom.atmosphere(true,stage,env,s)
	strip = Time.get_ticks_usec()-strip
	expect(hills._patches[Vector2i.ZERO]==middle and hills._patches.size()==49,"negative strip reuses overlap")
	expect(hills._patches[Vector2i(0,-2)].points[30]==fixed,"landmark stable across strip")
	for point in [Vector2(148,33),Vector2(-277,-988),Vector2(-12,13),Vector2.ZERO]:
		s.pos = point
		boom.atmosphere(true,stage,env,s)
		expect(hills._patches.size()==Land.COUNT,"bounded after travel")
		var box := hills.mesh.get_aabb()
		for axis in [Vector2.LEFT,Vector2.UP,Vector2.DOWN,Vector2.RIGHT]:
			var p: Vector2 = point+axis*70.
			expect(box.has_point(Vector3(p.x,2.,p.y)),"land beyond faded edge")
	expect(hills._patches[Vector2i.ZERO].points==middle.points,"same seed survives eviction")
	s.seed_value = -154
	boom.atmosphere(true,stage,env,s)
	expect(hills._patches[Vector2i.ZERO].points!=middle.points,"seed changes terrain")
	expect(world.atlas.chunks.is_empty() and world.atlas.frontier._districts.is_empty(),"no remote simulation generation")
	boom.atmosphere(false,stage,env,s)
	expect(not hills.visible,"special views hide land and sky")
	s.mode = "room"
	boom.atmosphere(true,stage,env,s)
	expect(not hills.visible,"room isolation")
	s.mode = "dungeon"
	boom.atmosphere(true,stage,env,s)
	expect(not hills.visible and env.fog_depth_end==19.,"existing cavern depth")
	stage.queue_free()
	await process_frame
	print("Sky depth ",checks," checks, ",errors," failures. Ground triangles ",face_count,". Headless CPU cold/strip us ",[cold,strip])
	quit(int(errors>0))
