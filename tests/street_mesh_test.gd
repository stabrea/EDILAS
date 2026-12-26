extends SceneTree
## Check actual wall triangles on the walking line. The lintel must clear
## the opening with the door swung in, including after the camera turns.
const House = preload("res://pilgrimage3d/street_house.gd")
var failed := 0
var checks := 0

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL street mesh ",label)
		failed += 1

func _initialize() -> void:
	for kind: String in ["home","shop","tavern"]:
		_inspect(kind)
	print("Street mesh ",checks," checks, ",failed," failures.")
	quit(int(failed>0))

func _inspect(kind: String) -> void:
	var sections := House.parts(kind)
	check(sections.size()==7 and sections.has_all(["Footing","West","East","Front","Back","Door","Roof"]),kind+" sections")
	if sections.size()!=7: return
	check(House.parts(kind).Roof == sections.Roof,kind+" cached mesh")
	var count := 0
	for id: String in sections:
		var mesh: ArrayMesh = sections[id]
		var normals_ok := true
		var vertex_ok := true
		for i: int in mesh.get_surface_count():
			check(mesh.surface_get_material(i) is ShaderMaterial,kind+" "+id+" timber finish")
			var data := mesh.surface_get_arrays(i)
			for v: Vector3 in data[Mesh.ARRAY_VERTEX]:
				if not v.is_finite(): vertex_ok = false
			for n: Vector3 in data[Mesh.ARRAY_NORMAL]:
				if not n.is_normalized(): normals_ok = false
			count += mesh.surface_get_array_index_len(i)/3
		check(vertex_ok and normals_ok,kind+" valid geometry "+id)
		if id in ["Footing","Front"]:
			var clear := true
			var faces := mesh.get_faces()
			for i: int in range(0,faces.size(),3):
				var a := faces[i]
				var b := faces[i+1]
				var c := faces[i+2]
				if minf(a.y,minf(b.y,c.y))>=2.4199: continue
				if minf(a.x,minf(b.x,c.x))>=.7899 or maxf(a.x,maxf(b.x,c.x))<=-.7899: continue
				if maxf(a.z,maxf(b.z,c.z))>5.0: clear = false
			check(clear,kind+" full 1.58 x 2.42 opening, "+id)
	var foot: AABB = sections.Footing.get_aabb()
	check(foot.size.x>=15 and foot.size.x<15.5 and foot.size.z>=11 and foot.size.z<11.5,kind+" foundation footprint")
	check(foot.end.y<.60,kind+" sill height")
	check(_hit(sections.Footing,Vector3.UP,Vector3.DOWN)==null,kind+" no second floor or platform")
	# Probe from both sides at a point off the posts and glazing. The
	# midpoint of the two faces must be exactly on the wall line.
	for id: String in ["East","West","Front","Back"]:
		var normal: Vector3 = {"East":Vector3.RIGHT,"West":Vector3.LEFT,"Front":Vector3.BACK,"Back":Vector3.FORWARD}[id]
		var distance := 7.5 if normal.x else 5.5
		var origin := normal*distance+Vector3.UP*1.311+normal.cross(Vector3.UP)*1.133
		var outside: Variant = _hit(sections[id],origin+normal,origin-normal)
		var inside: Variant = _hit(sections[id],origin-normal,origin+normal)
		check(outside!=null and inside!=null,kind+" wall on both sides "+id)
		if outside!=null and inside!=null:
			var mid: Vector3 = (outside+inside)*.5
			check(mid.distance_to(origin)<.035,kind+" same wall line "+id)
	check(sections.East.get_aabb().position.x>7.2 and sections.West.get_aabb().end.x< -7.2,kind+" room width")
	check(sections.Front.get_aabb().position.z>5.20 and sections.Back.get_aabb().end.z< -5.2,kind+" room depth")
	var closed: AABB = sections.Door.get_aabb()
	check(closed.position.x<-.77 and closed.end.x>.77 and closed.position.y>=0 and closed.end.y<2.42,kind+" door closes")
	var swing := Transform3D(Basis(Vector3.UP,PI*.5),House.HINGE).translated_local(-House.HINGE)
	var opened := swing*closed
	check(opened.end.x<-.50 and opened.position.z<4.1 and opened.end.z<5.6,kind+" swing clearance")
	check(sections.Roof.get_aabb().end.y>6.7,kind+" roof pitch")
	print(kind, " ",count," triangles, footprint ",foot,". Door after swing ",opened)

func _hit(mesh: ArrayMesh,a: Vector3,b: Vector3) -> Variant:
	var tris := mesh.get_faces()
	var nearest: Variant = null
	for i: int in range(0,tris.size(),3):
		var hit: Variant = Geometry3D.segment_intersects_triangle(a,b,tris[i],tris[i+1],tris[i+2])
		if hit!=null and (nearest==null or a.distance_squared_to(hit)<a.distance_squared_to(nearest)):
			nearest = hit
	return nearest
