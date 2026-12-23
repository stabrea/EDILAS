extends SceneTree
## Exercise presentation in a disposable session. Geometry counts are upper
## bounds on the source surfaces, not estimates of device frame time.
const Session = preload("res://core/session.gd")
const State = preload("res://core/state.gd")
const Palace = preload("res://pilgrimage3d/hours_palace.gd")
const Covenant = preload("res://story/covenant.gd")
const MOVING := ["Nerez","Face","OpenHand","HourHand","MinuteHand","Pendulum","Souls","Orbit"]
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL palace ", label)
		failures += 1

func snapshot(s: State) -> PackedByteArray:
	var data := {}
	for field: Dictionary in s.get_property_list():
		if field.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and field.type != TYPE_CALLABLE:
			data[field.name] = s.get(field.name)
	return var_to_bytes(data)

func resources(scene: Node3D) -> Array:
	var ids := []
	for part: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		ids.append([part.get_instance_id(),part.mesh.get_instance_id()])
	return ids

func geometry(scene: Node3D) -> void:
	var triangles := 0
	var surfaces := 0
	for part: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		var box := part.global_transform*part.get_aabb()
		if box.size.x>18.0 or box.size.z>18.0:
			check(part.global_transform.is_equal_approx(scene.global_transform),"district geometry stays in its own frame")
		check(box.position.is_finite() and box.end.is_finite() and box.size.length_squared()>0,"bounds "+str(part.name))
		for i: int in part.mesh.get_surface_count():
			var arrays := part.mesh.surface_get_arrays(i)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var n: int = vertices.size() if arrays[Mesh.ARRAY_INDEX]==null else arrays[Mesh.ARRAY_INDEX].size()
			check(n>0 and n%3==0,"complete faces "+str(part.name))
			surfaces += 1
			triangles += floori(n/3.0)
	check(surfaces>0 and surfaces<=30,"surface budget")
	check(triangles>0 and triangles<=50000,"triangle budget")
	print("Palace geometry ",triangles," triangles, ",surfaces," surfaces")

func floor_tiles(floor_mesh: MeshInstance3D) -> void:
	# A single overall bounding box would not detect holes in the platform.
	var covered := {}
	for index: int in floor_mesh.mesh.get_surface_count():
		var arrays := floor_mesh.mesh.surface_get_arrays(index)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array(range(verts.size()))
		for i: int in range(0,ids.size(),3):
			var face := PackedVector2Array()
			for j: int in 3:
				var v := floor_mesh.global_transform*verts[ids[i+j]]
				if v.y< -0.01 or v.y>0.06:
					break
				face.append(Vector2(v.x,v.z))
			if face.size()!=3 or absf((face[1]-face[0]).cross(face[2]-face[0]))<0.00001:
				continue
			var box := Rect2(face[0],Vector2.ZERO).expand(face[1]).expand(face[2])
			for x in range(maxi(-6,ceili(box.position.x)),mini(6,floori(box.end.x))+1):
				for z in range(maxi(-4,ceili(box.position.y)),mini(4,floori(box.end.y))+1):
					if Geometry2D.is_point_in_polygon(Vector2(x,z),face):
						covered[Vector2i(x,z)] = true
	for x in range(-6,7):
		for z in range(-4,5):
			var p := Vector2i(x,z)
			check(covered.has(p),"floor at "+str(p))

func landmarks(parts: Dictionary) -> void:
	var anchors := {"HourHand":Vector2(-4,-2),"Nerez":Vector2(0,-3),"Ledger":Vector2(4,-2),"Gate":Vector2(0,4)}
	for id: String in anchors:
		var part := parts[id] as Node3D
		var p := part.global_position
		var point: Vector2 = anchors[id]
		check(Vector2(p.x,p.z).distance_to(point)<0.8,"anchored "+id)
		if id=="Gate":
			var glyph := part as MeshInstance3D
			var box := glyph.global_transform*glyph.get_aabb()
			check(box.position.y>0.0 and box.end.y<0.2,"exit lies clear of the floor and below the pilgrim")
		else:
			check(p.y>=0.0 and p.y<4.0,"height of "+id)
	check(parts.Face.global_position.y>1.0,"head above throne")
	check(parts.HourHand.global_position.distance_to(parts.MinuteHand.global_position)<0.1,"hands share hub")

func clock_cycle(s: State, palace: Palace, parts: Dictionary) -> void:
	var hour := parts.HourHand as Node3D
	var minute := parts.MinuteHand as Node3D
	var h := hour.rotation.z
	var m := minute.rotation.z
	s.elapsed = 1.0
	palace.sync(s,false)
	var hour_turn := angle_difference(h,hour.rotation.z)
	var minute_turn := angle_difference(m,minute.rotation.z)
	check(hour_turn<0.0 and is_equal_approx(minute_turn,12*hour_turn),"minute hand moves twelve times as fast")
	s.elapsed = 15.0
	palace.sync(s,false)
	check(is_zero_approx(angle_difference(m,minute.rotation.z)),"minute hand returns after one turn")
	check(is_equal_approx(angle_difference(h,hour.rotation.z),-TAU/12),"hour hand advances one mark")
	s.elapsed = 180.0
	palace.sync(s,false)
	check(is_zero_approx(angle_difference(h,hour.rotation.z)) and is_zero_approx(angle_difference(m,minute.rotation.z)),"both hands return")

func pose(parts: Dictionary) -> Dictionary:
	var result := {}
	for part: String in parts:
		result[part] = parts[part].transform
	return result

func compare(parts: Dictionary, reference: Dictionary, still: bool) -> void:
	for id: String in MOVING:
		var current: Transform3D = parts[id].transform
		check(current.is_finite(),"finite transform "+id)
		check(current.is_equal_approx(reference[id])==still,("still " if still else "animated ")+id)

# The bargain can change while the world clock is paused, including under
# reduced motion. A time-only cache would leave the old choice on screen.
func branches(s: State, palace: Palace, parts: Dictionary) -> void:
	var cup := palace.find_child("Cup",true,false) as Node3D
	var second := palace.find_child("LastSecond",true,false) as Node3D
	var chain := palace.find_child("MinuteChain",true,false) as Node3D
	check(cup!=null and second!=null and chain!=null,"bargain props")
	if not cup or not second or not chain:
		return
	var covenant: Dictionary = Covenant.NONE.duplicate()
	covenant.met = true
	s.flags[Covenant.KEY] = covenant
	var ids := resources(palace)
	var dial := parts.MinuteHand.get_parent() as Node3D
	var front := dial.basis.z
	for branch: String in ["refused","bound","freed","open"]:
		covenant.branch = branch
		check(Covenant.valid(s.flags),"valid decision fixture "+branch)
		var before := snapshot(s)
		palace.sync(s,true)
		check((cup.basis.y.dot(Vector3.UP)< -0.98)==(branch=="refused"),"cup responds to "+branch)
		check(second.visible==(branch=="open"),"offering responds to "+branch)
		check(chain.visible==(branch=="bound"),"chain responds to "+branch)
		check((dial.basis.z.dot(front)<0.0)==(branch=="freed"),"clock face responds to "+branch)
		check(snapshot(s)==before,"presentation preserves "+branch)
		check(resources(palace)==ids,"reused objects after "+branch)
	covenant.branch = "bound"
	for t: float in [0.13,1.63,4.75,13.0]:
		s.elapsed=t
		palace.sync(s,false)
		check(chain.visible and is_zero_approx(angle_difference(chain.rotation.z,parts.MinuteHand.rotation.z)),"debt follows minute hand")
	covenant.branch = "freed"
	s.elapsed = 0.0
	palace.sync(s,false)
	var minute: float = parts.MinuteHand.rotation.z
	var hour: float = parts.HourHand.rotation.z
	s.elapsed = 1.0
	palace.sync(s,false)
	check(angle_difference(hour,parts.HourHand.rotation.z)>0.0,"freed hour reverses")
	check(angle_difference(minute,parts.MinuteHand.rotation.z)>0.0,"freed minute reverses")
	check(resources(palace)==ids,"motion resumes with same geometry")

func run() -> void:
	var game := Session.new()
	game.begin(1,1927,1)
	var s := game.s
	s.mode = "room"
	s.place = "hours_palace"
	s.pos = Vector2(0,3)
	var before := snapshot(s)
	var palace := Palace.new()
	root.add_child(palace)
	palace.sync(s,false)
	var parts := {}
	for id: String in MOVING+["Floor","Gate","Ledger"]:
		var part := palace.find_child(id,true,false) as Node3D
		check(part!=null,"named part "+id)
		if part:
			parts[id]=part
	if failures:
		palace.free()
		quit(1)
		return
	geometry(palace)
	floor_tiles(parts.Floor)
	landmarks(parts)
	var initial := pose(parts)
	var ids := resources(palace)
	clock_cycle(s,palace,parts)
	s.elapsed=1.237
	palace.sync(s,false)
	compare(parts,initial,false)
	var moving := pose(parts)
	for i: int in 120:
		s.elapsed=1.237+float(i)/30
		palace.sync(s,false)
	check(resources(palace)==ids,"no mesh rebuild during motion")
	s.elapsed=1.237
	palace.sync(s,false)
	compare(parts,moving,true)
	palace.sync(s,true)
	var quiet := pose(parts)
	for t: float in [2.0,7.125,46.2,3600.0]:
		s.elapsed=t
		palace.sync(s,true)
		compare(parts,quiet,true)
	s.elapsed=0.0
	palace.sync(s,false)
	compare(parts,initial,true)
	check(resources(palace)==ids,"reduced motion reuses batches")
	check(before==snapshot(s),"visuals leave session untouched")
	branches(s,palace,parts)
	palace.free()
	print("Palace ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
