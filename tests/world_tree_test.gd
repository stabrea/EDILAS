extends SceneTree
## Geometry, lighting and animation only. No saves are opened.
const Temple = preload("res://pilgrimage3d/world_tree.gd")
const State = preload("res://core/state.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL Yggdrasil ",why)

func snapshot(temple: Temple) -> Array:
	var values: Array = [temple._halo.transform,temple._young.transform,temple._orb.transform,
		temple._guardian.transform,temple._ilyra_arm.transform,temple._ilyra_head.transform,
		temple._ilyra_seed.transform,temple._heart.light_energy]
	for shader: ShaderMaterial in temple._winds:
		values.append(shader.get_shader_parameter("clock"))
	return values

func run() -> void:
	var s := State.new()
	s.mode = "room"
	s.place = "world_tree"
	var a := Temple.new()
	var born := Time.get_ticks_usec()
	root.add_child(a)
	print("Sanctuary first draw prep ",Time.get_ticks_usec()-born," microseconds")
	await process_frame
	var nodes := a.find_children("*","MeshInstance3D",true,false)
	expect(nodes.size()<=17,"batch count")
	var triangles := 0
	for mesh: MeshInstance3D in nodes:
		expect(mesh.mesh.get_surface_count()==1,"single surface "+str(mesh.name))
		var data := mesh.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		var finite := true
		for p: Vector3 in vertices:
			if not p.is_finite(): finite=false
		expect(finite,"finite vertices")
		expect(not indices.is_empty() and indices.size()%3==0,"triangles")
		triangles+=indices.size()/3
	print("Sanctuary ",nodes.size()," meshes, ",triangles," triangles")
	expect(triangles<45000,"mobile triangle budget")
	expect(a._guardian.position.distance_to(Vector3(0,0,-3))<0.21,"guardian on anchor")
	expect(a._young.position.distance_to(Vector3(-4,0.46,-2))<0.01,"sapling on anchor")
	expect(a._orb.position.distance_to(Vector3(4,0.79,-2))<0.01,"orb above pool")
	expect(a._winds.size()==4,"leaves, waterfalls, pollen, light")
	expect(a._heart.position.y>0 and a._heart.light_energy>0,"heart light")
	_sightlines(a,1.54)
	_sightlines(a,1.14)
	var prior := snapshot(a)
	s.elapsed=0.9
	a.sync(s,false)
	var moved := snapshot(a)
	for i in 8:
		expect(prior[i]!=moved[i],"moving part "+str(i))
	a.sync(s,true)
	expect(prior==snapshot(a),"return to still pose")
	for n: int in 25:
		s.elapsed+=0.25
		a.sync(s,true)
		expect(snapshot(a)==prior,"quiet lighting and poses")
	expect(not a._threads.visible and not a._glass.visible and not a._fruit.visible,"no early reveal")
	s.flags.covenant = {"branch":"bound","day":0,"prayer":""}
	a.sync(s,true)
	expect(a._threads.visible and not a._glass.visible,"cursed thread")
	s.flags.covenant.branch="freed"
	a.sync(s,true)
	expect(not a._threads.visible and a._glass.visible,"empty hourglass")
	s.flags.covenant.prayer="orchard"
	s.flags.covenant.day=s.day
	a.sync(s,true)
	expect(a._fruit.visible,"orchard in fruit")
	s.day+=1
	a.sync(s,true)
	expect(not a._fruit.visible,"prayer changes with day")
	s.flags.clear()
	a.sync(s,true)
	born=Time.get_ticks_usec()
	var b := Temple.new()
	root.add_child(b)
	print("Sanctuary cached prep ",Time.get_ticks_usec()-born," microseconds")
	for key: String in Temple._baked:
		expect(a.get_node(key).mesh==b.get_node(key).mesh,"reused "+key)
	b.sync(s,false)
	expect(snapshot(a)==prior,"per-room animation isolated")
	born=Time.get_ticks_usec()
	for i: int in 300:
		s.elapsed+=1.0/60.0
		b.sync(s,false)
	print("Sanctuary average tick ",(Time.get_ticks_usec()-born)/300.0," microseconds")
	a.queue_free()
	b.queue_free()
	await process_frame
	print("Yggdrasil ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func _sightlines(a: Temple, height: float) -> void:
	# Trace from a pilgrim’s head and chest in every open cell toward the real
	# projection, ignoring the intentionally translucent lights and pollen.
	var toward := Temple.FRONT*cos(0.60)+Vector3.UP*sin(0.60)
	var blockers := ["Basalt","Sunstone","Mantle","Falls"]
	for node_name: String in blockers:
		var mesh: MeshInstance3D = a.get_node(node_name)
		var triangles := mesh.mesh.get_faces()
		for x: int in range(-6,7):
			for y: int in range(-4,5):
				var player := Vector3(x,height,y)
				if Vector2i(x,y) in [Vector2i(-4,-2),Vector2i(0,-3),Vector2i(4,-2)]: continue
				var clear := true
				for idx: int in range(0,triangles.size(),3):
					if triangles[idx].y<height and triangles[idx+1].y<height and triangles[idx+2].y<height: continue
					if Geometry3D.ray_intersects_triangle(player,toward,triangles[idx],triangles[idx+1],triangles[idx+2])!=null:
						clear=false
						break
				expect(clear,"body obscured from %s by %s"%[player,node_name])
