extends SceneTree
## Verify the shared render meshes in memory without touching a record.
const Buildings = preload("res://pilgrimage3d/buildings.gd")
var checks := 0
var failures := 0

func expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL building ",label)

func validate(kind: String,region: int) -> void:
	var anchor := {"art":kind,"region":region}
	var start := Time.get_ticks_usec()
	var house := Buildings.make(anchor) as MeshInstance3D
	var build_us := Time.get_ticks_usec()-start
	var copy := Buildings.make(anchor) as MeshInstance3D
	var mesh := house.mesh
	expect(mesh == copy.mesh,"reuse "+kind)
	expect(mesh.get_surface_count()==2 and house.get_child_count()==0,"two surface budget "+kind)
	var rise := mesh.get_aabb()
	expect(rise.position.y>=-0.02 and rise.end.y<=(5.5 if kind=="town" else 4.85),"preserve height "+kind)
	expect(rise.position.x>=-1.85 and rise.end.x<=1.87 and rise.position.z>=-1.85 and rise.end.z<=1.85,"wall footprint "+kind)
	var triangles := 0
	for index: int in mesh.get_surface_count():
		var data := mesh.surface_get_arrays(index)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		var ids: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		if index==0:
			check_lane(vertices,kind)
		else:
			check_glass(vertices,kind)
		triangles += ids.size()/3
		var invalid := 0
		for i in range(0,ids.size(),3):
			var a := ids[i]
			var b := ids[i+1]
			var c := ids[i+2]
			var cross := (vertices[b]-vertices[a]).cross(vertices[c]-vertices[a])
			if not cross.is_finite() or cross.dot(normals[a])>=0:
				invalid += 1
		expect(invalid==0,kind+" surface "+str(index)+" bad triangles "+str(invalid))
	expect(triangles<=3950,kind+" budget")
	print("House ",kind,region," ",triangles," triangles, ",build_us," µs, ",rise)
	house.free()
	copy.free()

func check_lane(vertices: PackedVector3Array,kind: String) -> void:
	var inset := false
	var hem: Dictionary = {}
	var scroll := 0
	for v in vertices:
		# Keep a clear 0.60-wide lane between the steps and the lintel.
		if absf(v.x)<.30 and v.z>1.58 and v.y>.36 and v.y<1.94:
			inset = true
		if v.x>1.80 and v.y>1.55 and v.y<1.75:
			hem[roundi(v.y*100)] = true
		if absf(v.z)<.13 and v.y>3.3 and absf(v.x)<.56:
			scroll += 1
	expect(not inset,kind+" doorway keeps the interaction lane open")
	expect(scroll>50,kind+" profiled ridge")
	if kind=="shop":
		expect(hem.size()>=3,"cloth hem has a curved outline")

func check_glass(vertices: PackedVector3Array,kind: String) -> void:
	var lamp := false
	var east_lamp := false
	var middle := false
	var doorway := 0
	for v in vertices:
		lamp = lamp or v.z>1.70 and absf(v.x-.6)<.11
		east_lamp = east_lamp or v.x>1.70 and absf(v.z-1.265)<.11
		middle = middle or v.x>1.44 and absf(v.z)<.32 and v.y<1.9
		if absf(v.x)<.46 and v.z>1.47 and v.y>1.5:
			doorway += 1
	expect(lamp,kind+" porch lantern")
	expect(east_lamp==(kind=="tavern"),kind+" tavern lantern attached to the east wall")
	expect(middle==(kind in ["home","tavern"]),kind+" central side window")
	expect(doorway>=24,kind+" transom")

func _initialize() -> void:
	for kind: String in ["home","tavern","shop"]:
		validate(kind,0)
	for i: int in 7:
		validate("town",i)
	print("Building checks ",checks," failures ",failures)
	quit(1 if failures else 0)
