extends SceneTree
## Geometry checks run with the dummy renderer. They do not assert visual
## quality or GPU timing. No scene or campaign data is read from disk.
const Floor = preload("res://pilgrimage3d/terrain.gd")
const State = preload("res://core/state.gd")
const World = preload("res://world/world.gd")
var _checks := 0
var _errors := 0

func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		printerr("FAIL ", label)

func _chunk(w: World,s: State,area: Rect2i) -> Array:
	var block := Floor.build(w,s,area) as MeshInstance3D
	var mesh := block.mesh
	block.free()
	_check(mesh and mesh.get_surface_count()==1,"single surface "+str(area))
	if not mesh:
		return []
	var shader := mesh.surface_get_material(0) as ShaderMaterial
	_check(is_instance_valid(shader.get_shader_parameter("fleck")),"brush texture")
	_check(shader.get_shader_parameter("flow")==(0.0 if s.flags.get("reduced",false) else 1.0),"water motion preference")
	var arrays := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i: int in range(0,ids.size(),3):
		var a := ids[i]
		var b := ids[i+1]
		var c := ids[i+2]
		var cross := (v[b]-v[a]).cross(v[c]-v[a])
		if not cross.is_finite() or cross.length_squared()<=0.0:
			_check(false,"nonfinite or degenerate face")
			break
		if uv[a].x > 0 and cross.dot(normals[a])>=0:
			_check(false,"surface winding "+str(uv[a]))
			break
	var floors := {}
	for i: int in range(0,ids.size(),3):
		var index := ids[i]
		var point := v[index]
		if uv[index].x>=1.0 and uv[index].x<=7.0 and point.y<=0.001 and normals[index].y>0.999:
			floors[Vector2i(roundi(point.x+0.5),roundi(point.z+0.5))] = true
	for z: int in range(area.position.y,area.end.y):
		for x: int in range(area.position.x,area.end.x):
			var p := Vector2i(x,z)
			if w.tile(p).ground != "wall":
				_check(floors.has(p),"floor at "+str(p))
	return arrays

func _initialize() -> void:
	var s := State.new()
	var w := World.new()
	w.configure(s)
	var bank := _chunk(w,s,Rect2i(-4,0,12,16))
	var lower := _chunk(w,s,Rect2i(-4,8,12,8))
	var upper := _chunk(w,s,Rect2i(-4,0,12,8))
	for kind: int in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV]:
		_check(bank[kind]==upper[kind]+lower[kind],"chunk seam, surface channel %d"%kind)
	var repeat := _chunk(w,s,Rect2i(-4,0,12,8))
	_check(upper[Mesh.ARRAY_VERTEX]==repeat[Mesh.ARRAY_VERTEX],"repeatable details")
	s.day += 7
	var summer := _chunk(w,s,Rect2i(-4,0,12,8))
	_check(summer[Mesh.ARRAY_COLOR]!=upper[Mesh.ARRAY_COLOR],"season change")
	s.flags.reduced = true
	_chunk(w,s,Rect2i(-4,0,12,8))
	s.mode = "room"
	for place: String in ["home","shop","tavern"]:
		s.place=place
		w.configure(s)
		var room := _chunk(w,s,Rect2i(-8,-6,16,12))
		# Both sides have physical walls now. A negative surface tag
		# lets the lens cut only the intervening face from outside.
		var faces := {}
		var soffit := false
		var walls:PackedVector3Array=room[Mesh.ARRAY_VERTEX]
		var tags:PackedVector2Array=room[Mesh.ARRAY_TEX_UV]
		var normals:PackedVector3Array=room[Mesh.ARRAY_NORMAL]
		for i in walls.size():
			if walls[i].y<2.4:continue
			if int(tags[i].y) in [-1,-2,-3,-4]:faces[int(tags[i].y)] = true
			if tags[i].y==-8 and normals[i].y<-.99:soffit=true
		_check(faces.size()==4,"four cutaway walls "+place)
		_check(soffit,"ceiling visible from inside "+place)
	s.mode="dungeon"
	for region: int in 7:
		s.place="dungeon%d"%region
		s.region=region
		w.configure(s)
		_chunk(w,s,Rect2i(Vector2i(w.spawn())-Vector2i(4,4),Vector2i(8,8)))
	s.mode = "shadow_field"
	w.configure(s)
	_chunk(w,s,Rect2i(27,27,8,8))
	print("Terrain geometry ",_checks," checks, ",_errors," failures")
	quit(1 if _errors else 0)
