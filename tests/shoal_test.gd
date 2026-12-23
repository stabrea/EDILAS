extends SceneTree
## Capture vertices before handing them to the renderer so this also runs
## against the headless driver. No save directory or graphics context needed.
const State = preload("res://core/state.gd")
const Angling = preload("res://view/angling.gd")
const Fishing = preload("res://journey/fishing.gd")
const Water = preload("res://pilgrimage3d/atmosphere.gd")

class Capture extends "res://pilgrimage3d/atmosphere.gd":
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()

	func _tri(a: Vector3,b: Vector3,c: Vector3,ink: Color) -> void:
		vertices.push_back(a)
		vertices.push_back(b)
		vertices.push_back(c)
		colors.push_back(ink)

	func clear() -> void:
		vertices.clear()
		colors.clear()

var fx := Capture.new()
var camera := Camera3D.new()
var tiles := {}
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		if failures < 5:
			printerr("FAIL shoal ",label)
		failures += 1

func tile(p: Vector2i) -> Dictionary:
	return tiles.get(p,{"ground":"grass","object":"","region":0})

func inside_water(s: State) -> bool:
	for v: Vector3 in fx.vertices:
		var cell := Vector2i(Vector2(v.x,v.z).round())
		if not v.is_finite() or not tiles.has(cell) or s.blocks.has(cell):
			return false
	return true

func bank(run: Vector2i) -> void:
	var s := State.new()
	var pool := Vector2i(4,6)
	s.tile_fn = tile
	s.pos = Vector2(pool)+Vector2.UP
	tiles.clear()
	tiles[pool] = {"ground":"water","object":"fish","region":0}
	if run!=Vector2i.ZERO:
		tiles[pool+run] = {"ground":"water","object":"","region":0}
	var maximum := 0.0
	for index: int in 120:
		fx.clear()
		fx._school(s,index*0.087,null,null,false,true)
		expect(fx.colors.size()>25 and fx.colors.size()<=64,"near silhouette budget")
		expect(inside_water(s),"shoreline "+str(run))
		for v: Vector3 in fx.vertices:
			maximum = maxf(maximum,(Vector2(v.x,v.z)-Vector2(pool)).dot(Vector2(run)))
	expect(maximum>0.78 or run==Vector2i.ZERO,"uses open water")
	if run!=Vector2i.ZERO:
		s.blocks[pool+run] = ["bridge"]
		for index: int in 16:
			fx.clear()
			fx._school(s,index*0.53,null,null,false,true)
			expect(inside_water(s),"new bridge")
	s.blocks[pool] = ["bridge"]
	fx.clear()
	fx._school(s,0.0,null,null,false,false)
	expect(fx.vertices.is_empty(),"bridge hides pool")
	s.blocks.clear()
	s.depleted[pool] = s.day+1
	fx._school(s,0.0,null,null,false,false)
	expect(fx.vertices.is_empty(),"depleted pool hidden")
	s.day += 1
	s.pos = Vector2(pool)+Vector2.UP*8
	fx._school(s,0.0,null,null,false,true)
	expect(fx.colors.size()==8,"distant fish returns with simplified geometry")

func landing() -> void:
	var rod := Angling.new()
	var s := State.new()
	s.pos = Vector2(4,5)
	var landed := {}
	for species: String in Fishing.FISH:
		rod.landed(Vector2i(4,6),species)
		var quiet := 0
		var moving := {}
		for i: int in 28:
			rod.landing = 1.2-0.042*i
			fx.clear()
			fx._cast(s,rod,true)
			if i==0: quiet = hash(fx.vertices)
			expect(quiet==hash(fx.vertices),"still catch for "+species)
			landed[hash(fx.colors)] = true
			fx.clear()
			fx._cast(s,rod,false)
			moving[hash(fx.vertices)] = true
			expect(fx.colors.size()<=180 and fx.colors.size()>=110,"single catch budget")
		expect(moving.size()==28,"animated lift")
		var mouth := Vector3(4,1.2,5)
		var heading := (fx._camera.y+fx._camera.x).normalized()
		fx.clear()
		fx._fish(mouth,heading,1.42,1.2,species,true,true)
		var tail := fx.vertices[1]
		expect(fx.vertices.has(mouth),"mouth at hook")
		fx.clear()
		fx._fish(mouth,heading,1.42,2.8,species,true,true)
		expect(fx.vertices.has(mouth) and not tail.is_equal_approx(fx.vertices[1]),"tail flex with anchored mouth")
	expect(landed.size()==5,"five distinct palettes")

func turning() -> void:
	# At this heading the two flanks exchange their draw order.
	var heading := Vector3(fx._camera.z.x,0.0,fx._camera.z.z).normalized()
	fx.clear()
	fx._fish(Vector3.ZERO,heading.rotated(Vector3.UP,-0.001),0.76,2.37,"trout",false,true)
	var before := fx.vertices[1]
	fx.clear()
	fx._fish(Vector3.ZERO,heading.rotated(Vector3.UP,0.001),0.76,2.37,"trout",false,true)
	expect(before.distance_to(fx.vertices[1])<0.005,"tail stays continuous through a bank")

func measure(batch: Water, s: State) -> void:
	# Test a fresh state so the terrain cache sees the new set of pools.
	for spot: Vector2i in [Vector2i(2,9),Vector2i(7,8)]:
		tiles[spot] = {"ground":"water","object":"fish","region":0}
	var pond := State.new()
	pond.tile_fn = tile
	pond.pos = s.pos
	var samples: Array[int] = []
	for i: int in 260:
		pond.elapsed += 0.05
		var start := Time.get_ticks_usec()
		batch.sync(pond,null,false,camera)
		if i>=20:
			samples.append(Time.get_ticks_usec()-start)
	samples.sort()
	print("Three pool batch CPU, 240 refreshes, median ",samples[119]," μs, p95 ",samples[227]," μs")

func run() -> void:
	root.add_child(camera)
	camera.position = Vector3(10,13,10)
	camera.look_at(Vector3.ZERO)
	fx._camera = camera.global_basis
	for run_dir: Vector2i in [Vector2i.ZERO,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.UP]:
		bank(run_dir)
	landing()
	turning()
	var s := State.new()
	s.tile_fn = tile
	s.pos = Vector2(4,5)
	var batch := Water.new()
	root.add_child(batch)
	var rod := Angling.new()
	rod.landed(Vector2i(4,6),"lantern")
	for frame: int in 20:
		s.elapsed += 1.0/24.0
		rod.landing -= 1.0/24.0
		batch.sync(s,rod,false,camera)
		expect(batch._batch.get_surface_count()==1 and batch._batch.get_aabb().is_finite(),"one finite batch")
	if OS.get_cmdline_user_args().has("--profile"):
		measure(batch,s)
	fx.free()
	batch.queue_free()
	camera.queue_free()
	await process_frame
	print("Pond ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
