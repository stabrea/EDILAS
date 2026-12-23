extends SceneTree
## In-memory coverage of the same climate cache, field and wing poses as play.
const State := preload("res://core/state.gd")
const World := preload("res://world/world.gd")
const Terrain := preload("res://pilgrimage3d/terrain.gd")
const Air := preload("res://pilgrimage3d/atmosphere.gd")

class Capture extends "res://pilgrimage3d/atmosphere.gd":
	var vertices := PackedVector3Array()
	var light := 0.0
	func _tri(a: Vector3,b: Vector3,c: Vector3,ink: Color) -> void:
		vertices.append(a)
		vertices.append(b)
		vertices.append(c)
		light = maxf(light,ink.a)
	func clear() -> void:
		vertices.clear()
		light = 0.0

var checks := 0
var failures := 0
var world := World.new()
var camera := Camera3D.new()
var state := State.new()

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures<5: printerr("FAIL biome ",label)

func weather() -> void:
	var area := Rect2i(-4,-4,8,8)
	var ground := Terrain.build(world,state,area) as MeshInstance3D
	var original := ground.mesh
	var cells := {Vector2i.ZERO:ground}
	var untouched := ground.get_active_material(0) as ShaderMaterial
	var last_rain := -1.0
	for forecast: String in ["clear","fog","rain","storm"]:
		state.weather = forecast
		Terrain.apply_climate(cells,state)
		var shader := ground.get_surface_override_material(0) as ShaderMaterial
		var rain: float = shader.get_shader_parameter("rain")
		expect(rain>last_rain,"wetness " + forecast)
		last_rain = rain
		expect(shader.get_shader_parameter("frost")==0.0,"no frost during " + forecast)
		expect(original==ground.mesh,"no geometry rebuild")
	expect(untouched.get_shader_parameter("rain")==0.0,"other sessions remain dry")
	state.weather="snow"
	state.day=23
	state.flags.reduced = true
	Terrain.apply_climate(cells,state)
	var dry := ground.get_surface_override_material(0) as ShaderMaterial
	expect(dry.get_shader_parameter("frost")==1.0 and dry.get_shader_parameter("rain")==0.0,"winter precipitation")
	expect(dry.get_shader_parameter("flow")==0.0,"reduced effects")
	state.mode="room"
	expect(Terrain.climate(state)==Terrain.Climate.DRY,"dry floor in snow")
	state.mode="dungeon"
	expect(Terrain.climate(state)==Terrain.Climate.DRY,"indoor shader does not inherit snow")
	state.mode="field"
	state.weather="clear"
	expect(Terrain.climate(state)==Terrain.Climate.FROST,"winter ground survives a clear sky")
	var colors := {}
	for day: int in [1,8,15,22,29]:
		state.day=day
		var slab := Terrain.build(world,state,area) as MeshInstance3D
		var geo := slab.mesh.surface_get_arrays(0)
		colors[day] = geo[Mesh.ARRAY_COLOR]
		expect(geo[Mesh.ARRAY_VERTEX].size()<9500,"bounded grass geometry")
		slab.free()
	expect(colors[1]==colors[29] and colors[1]!=colors[15] and colors[15]!=colors[22],"seasonal cycle")
	ground.free()

func animals() -> void:
	var ink := Capture.new()
	ink._camera=camera.global_basis
	state.day=1
	state.minute=745
	state.flags.reduced = false
	state.pos=Vector2(4,5)
	ink._school(state,0.0,world,null,false,true)
	expect(ink._spots.size()>=3 and ink._plants.has(Vector2i(6,5)),"pond and habitat scan")
	ink._grove.clear()
	ink.clear()
	ink._seasons(state,3.0)
	var butterflies := ink.vertices.duplicate()
	expect(butterflies.size()>0 and butterflies.size()<=6*12*3,"afternoon pollinator cap")
	ink.clear()
	ink._seasons(state,3.15)
	expect(butterflies!=ink.vertices,"wing motion")
	state.minute=1210
	ink.clear()
	ink._seasons(state,3.0)
	expect(ink.vertices.size()>0 and ink.vertices.size()<=6*4*6*3 and ink.vertices!=butterflies,"evening fireflies")
	state.day=22
	ink.clear()
	ink._seasons(state,3.0)
	expect(ink.vertices.is_empty(),"insects sleep in winter")
	state.day=1
	for p: Vector2i in ink._plants:
		state.blocks[p]=["floor"]
	ink._seasons(state,3.0)
	expect(ink.vertices.is_empty(),"no flowers under building")
	state.blocks.clear()
	state.minute=580
	ink._flock(state,0.0)
	var birds := ink.vertices.duplicate()
	expect(birds.size()>=90 and birds.size()<=210,"bird silhouette budget")
	state.pos+=Vector2(2,0)
	ink.clear()
	ink._flock(state,0.0)
	expect(ink.vertices==birds,"flight path independent of player's steps")
	ink.clear()
	ink._flock(state,0.08)
	expect(ink.vertices!=birds,"wingbeats move")
	state.pos=Vector2(4,5)
	ink.clear()
	state.weather="storm"
	ink._storm(state,0.55)
	expect(ink.vertices.size()<=430*3 and ink.vertices.size()>152*6,"storm with puddle splashes")
	ink.free()

func budget() -> void:
	var scene := Air.new()
	root.add_child(scene)
	var geometry := Capture.new()
	var samples: Array[int] = []
	state.pos=Vector2(4,5)
	for i: int in 245:
		state.weather = ["clear","clear","rain","storm","snow"][i%5]
		state.minute = 750 if i%5!=1 else 1240
		state.elapsed = 0.05*i
		var start := Time.get_ticks_usec()
		scene.sync(state,null,false,camera,world)
		if i>=5: samples.append(Time.get_ticks_usec()-start)
		expect(scene._batch.get_surface_count()==1 and scene._batch.get_aabb().is_finite(),"one bounded batch")
		if i<25:
			geometry.clear()
			geometry.sync(state,null,false,camera,world)
			expect(geometry.vertices.size()<=3300 and not geometry.vertices.is_empty(),"visible pond draw budget")
	samples.sort()
	print("Weather and pond CPU, 240 forced updates, median ",samples[119]," us, p95 ",samples[227]," us")
	state.pos=Vector2(0,0)
	state.mode="room"
	scene.sync(state,null,true,camera,world)
	expect(scene._batch.get_surface_count()==0 and scene._plants.is_empty(),"indoors resets outdoor habitats")
	geometry.free()
	scene.free()

func run() -> void:
	world.configure(state)
	state.tile_fn = world.tile
	root.add_child(camera)
	camera.position = Vector3(10,13,10)
	camera.look_at(Vector3.ZERO)
	weather()
	animals()
	budget()
	camera.free()
	print("Biome ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
