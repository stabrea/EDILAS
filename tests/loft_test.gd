extends SceneTree
## Verify the room footprint, the height profile and the actual walkable mesh.
const Loft = preload("res://pilgrimage3d/home_loft.gd")
const Rooms = preload("res://world/rooms.gd")
const State = preload("res://core/state.gd")
var checks := 0
var errors := 0
var faces := PackedVector3Array()

func check(ok: bool, reason: String) -> void:
	checks+=1
	if not ok:
		if errors<10: printerr("FAIL loft ",reason)
		errors+=1

func _surface(p: Vector2) -> float:
	var h := 0.0
	for i: int in range(0,faces.size(),3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(p.x,2,p.y),Vector3.DOWN,faces[i],faces[i+1],faces[i+2])
		if hit!=null: h=maxf(h,hit.y)
	return h

func _walk(room: Rooms,start: Vector2,end: Vector2) -> void:
	var before := Loft.height(start)
	check(is_equal_approx(before,.64),"starts on the landing")
	for i: int in 151:
		var p := start.lerp(end,i/150.)
		var h := Loft.height(p)
		check(not room.cells[Vector2i(p.round())].solid,"path clear "+str(p))
		check(h<=before+.0001 and h>=before-.039,"smooth descent "+str(p))
		before=h
	check(is_zero_approx(before),"ends at floor level")

func _initialize() -> void:
	var state := State.new()
	state.mode="room"
	state.place="home"
	var room := Rooms.new(state)
	var loft := Loft.build() as MeshInstance3D
	var other := Loft.build() as MeshInstance3D
	var details := loft.get_node("Bedside") as MeshInstance3D
	check(loft.mesh==other.mesh and details.mesh==other.get_node("Bedside").mesh,"reused static batches")
	check(loft.mesh.get_surface_count()==1 and details.mesh.get_surface_count()==1,"two draw calls")
	faces=loft.mesh.get_faces()
	var tris := (faces.size()+details.mesh.get_faces().size())/3.
	check(tris<6000 and tris>0,"triangle budget "+str(tris))
	for mesh: Mesh in [loft.mesh,details.mesh]:
		var arrays := mesh.surface_get_arrays(0)
		var okay := true
		for n: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
			if not n.is_finite() or n.is_zero_approx(): okay=false
		for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			# Vertices shared by two cells on the west wall belong to the inside cell.
			var cell := Vector2i(floori(v.x+.5),floori(v.z+.5))
			if not v.is_finite() or not room.cells.has(cell):
				printerr("Invalid vertex ",v)
				okay=false
			if v.y>Loft.TOP+.17 and Vector2i(roundi(v.x),roundi(v.z))!=Vector2i(-3,-4): okay=false
		check(okay,"finite geometry inside room, dresser confined to lamp cell")
	for p: Vector2 in [Vector2(-5,-3), Vector2(-3,-4),Vector2(-4,-3)]:
		check(is_equal_approx(_surface(p),.64) and is_equal_approx(Loft.height(p),.64),"supported "+str(p))
	for p: Vector2 in [Vector2(-7,-1),Vector2(-6.64,-1.49),Vector2(-2.53,-5.18),Vector2(-5,1),Vector2(0,-4),Vector2(4,-3),Vector2(0,5)]:
		check(is_zero_approx(_surface(p)) and is_zero_approx(Loft.height(p)),"clear "+str(p))
	_walk(room,Vector2(-4,-3),Vector2(-4,0))
	_walk(room,Vector2(-4,-3),Vector2(-1,-3))
	_walk(room,Vector2(-6,-3),Vector2(-7,-1))
	for i: int in 3:
		var y := .48-i*.16
		for p: Vector2 in [Vector2(-4,-1.57+i*.26),Vector2(-2.345+i*.31,-3),Vector2(-7,-2.812+i*.336),Vector2(-3.23+i*.30,-5)]:
			check(is_equal_approx(Loft.height(p),y) and is_equal_approx(_surface(p),y),"tread matches mesh "+str(p))
	print("Loft ",checks," checks, ",errors," failures, ",tris," triangles.")
	loft.free()
	other.free()
	quit(1 if errors else 0)
