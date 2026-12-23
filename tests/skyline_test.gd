extends SceneTree
## Free-standing geometry and mobility tests, no save access.
const Skyline = preload("res://pilgrimage3d/skyline.gd")
const State = preload("res://core/state.gd")
var checks := 0
var failures := 0
var city := Skyline.new()
var s := State.new()

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL skyline ",label)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.add_child(city)
	s.place = "skyline"
	s.mode = "room"
	city.sync(s,false)
	expect(city.get_node("Laboratory").position==Vector3(-4,0,-2),"lab")
	expect(city.get_node("NightKitchen").position==Vector3(4,0,-2),"food")
	expect(city.get_node("Exchange").position==Vector3(0,0,-3),"station")
	var count := 0
	var tris := 0
	for host: MeshInstance3D in city.find_children("*","MeshInstance3D",true,false):
		for layer in host.mesh.get_surface_count():
			count+=1
			var arrays: Array = host.mesh.surface_get_arrays(layer)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			tris += ids.size()/3
			var faults := 0
			for i in range(0,ids.size(),3):
				var a := ids[i]
				var b := ids[i+1]
				var c := ids[i+2]
				var n := (verts[b]-verts[a]).cross(verts[c]-verts[a])
				if not n.is_finite() or n.length_squared()<=0.0 or not normals[a].is_finite():
					faults += 1
			expect(faults==0,str(host.get_path())+" invalid triangles "+str(faults))
	print("Skyline ",count," draws, ",tris," triangles")
	expect(count<=48 and tris<=33000,"district budget")
	var train := city._train
	var frozen := train.transform
	var cabs := []
	for taxi: Node3D in city._taxis: cabs.append(taxi.transform)
	s.elapsed=5.0
	city.sync(s,false)
	expect(train.position.x>4,"tram leaves")
	var flight := city._display.transform
	for i in 4: expect(city._taxis[i].transform!=cabs[i],"courier flies")
	city.sync(s,true)
	expect(train.transform==frozen,"resting tram")
	expect(city._display.transform!=flight,"display still")
	var fixed := city._display.transform
	for step in 60:
		s.elapsed+=.14
		city.sync(s,true)
		expect(city._display.transform==fixed and train.transform==frozen,"no motion in reduced mode")
		for i in 4: expect(city._taxis[i].transform==cabs[i],"quiet traffic")
	var other := Skyline.new()
	root.add_child(other)
	expect(city.get_node("Concourse/Structure").mesh==other.get_node("Concourse/Structure").mesh,"reused plaza")
	var start := Time.get_ticks_usec()
	for step in 360:
		s.elapsed=step*.075
		city.sync(s,false)
		expect(absf(train.position.z+5.86)<.01 and train.position.is_finite(),"tram on rail")
		for i in city._taxis.size():
			var taxi: Node3D = city._taxis[i]
			var pos := taxi.position
			expect(pos.is_finite() and (absf(pos.x)>7.0 or absf(pos.z)>5.0),"traffic avoids walkable tiles")
			if absf(pos.z-train.position.z)<1.5:
				expect(pos.y>train.position.y+1.53 or pos.y<train.position.y-.48,"tram clearance")
			for j in i:
				var sep := (pos-city._taxis[j].position).abs()
				expect(sep.x>1.42 or sep.z>1.42 or sep.y>.70,"courier lane separation")
	print("Skyline 360 motion checks ",Time.get_ticks_usec()-start," µs")
	city.free()
	other.free()
	print("Skyline checks ",checks," failures ",failures)
	quit(1 if failures else 0)
