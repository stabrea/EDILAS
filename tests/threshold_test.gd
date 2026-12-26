extends SceneTree
## Pure geometry and presentation test, independent of saved games.
const Buildings = preload("res://pilgrimage3d/buildings.gd")
const Threshold = preload("res://pilgrimage3d/threshold.gd")
var errors := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL threshold ",label)
		errors += 1

# Check the eye-level path through real triangles, including transformed
# children. A visible full-width wall behind the door must fail this test.
func blocked(node: Node3D, parent: Transform3D = Transform3D.IDENTITY) -> bool:
	if not node.visible: return false
	var world := parent*node.transform
	if node is MeshInstance3D:
		var triangles: PackedVector3Array = node.mesh.get_faces()
		var inverse := world.affine_inverse()
		var a := inverse*Vector3(.05,1.12,2)
		var b := inverse*Vector3(.05,1.12,-.45)
		for i in range(0,triangles.size(),3):
			if Geometry3D.segment_intersects_triangle(a,b,triangles[i],triangles[i+1],triangles[i+2])!=null:
				return true
	for child: Node3D in node.get_children():
		if blocked(child,world): return true
	return false

func _initialize() -> void:
	var anchor := {"id":"home","art":"home","kind":"room"}
	var house := Buildings.make(anchor) as Threshold
	var copy := Buildings.make(anchor) as Threshold
	var porch := Buildings.make({"id":"porch_1","art":"home","dye":3}) as MeshInstance3D
	check(not porch.has_method("approach") and porch.get_child_count()==0,"preserve Northgate porches")
	check(house.mesh==copy.mesh and house._front.mesh==copy._front.mesh,"cached shells")
	check(house._front.visible and not house._room.visible,"closed at rest")
	check(blocked(house),"solid closed door")
	var step := Vector2(0,2)
	house.approach(step,Vector2.DOWN,.1,false)
	check(house._front.visible and house._hinge.rotation.y>0 and house._room.visible,"door first")
	house.approach(step,Vector2.DOWN,.085,false)
	check(house._front.visible and not blocked(house),"see through real doorway before roof cut")
	var down := Vector2(1,1).normalized()
	check(house.approach(step,down,0,true)==1.0,"reduced motion")
	check(not blocked(house),"clear path to hearth")
	check(not house._front.visible and not house._east.visible and house._west.visible,"east sightline")
	check(house._hinge.rotation.y>PI*.5 and copy._hinge.rotation.y==0,"leaf swings clear independently")
	for item: String in ["bed","table","stove","hearth"]:
		var prop := house._room.get_node("Haven_"+item) as MeshInstance3D
		var bounds := prop.transform*prop.get_aabb()
		check(bounds.position.y>=.39 and bounds.end.y<2.42 and bounds.position.x>=-1.4 and bounds.end.x<=1.4 and bounds.position.z>=-1.4 and bounds.end.z<=1.4,"inside walls "+item)
	check(house._room.has_node("Haven_hearth/Hearthlight"),"firelight")
	house.approach(step,Vector2(-1,1).normalized(),0,false)
	check(house._east.visible and not house._west.visible,"west sightline")
	house.approach(Vector2(0,-2),down,.5,false)
	check(house._front.visible and house._east.visible and house._west.visible and not house._room.visible and house._hinge.rotation.y==0.0,"restore")
	house.free()
	copy.free()
	porch.free()
	print("Farmhouse threshold failures ",errors)
	quit(1 if errors else 0)
