extends SceneTree
## Check the supplied appearance controls against the real animated portrait.
const Stage = preload("res://ui/creator_stage.gd")
const Appearance = preload("res://actors/appearance.gd")
const Face = preload("res://pilgrimage3d/hero_face.gd")
const Geometry = preload("res://pilgrimage3d/hero_mesh.gd")
var checks := 0
var errors := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		printerr("FAIL portrait ",message)
		errors+=1

func _sculpt(detail: bool) -> void:
	var g := Geometry.new()
	var parts: Array = []
	Face.build(g,Appearance.preset(2),detail,53,parts)
	var tip := 0.0
	var socket := 1.0
	for i in parts[0]:
		var v := g._verts[i]
		if absf(v.x)<0.003 and absf(v.y+0.044)<0.005:
			tip=maxf(tip,v.z)
		if absf(v.x-0.05)<0.007 and absf(v.y+0.009)<0.005:
			socket=minf(socket,v.z)
	_check(tip>0.145 and socket<0.11,"nose and recess")
	for offset in [0,6]:
		var min_z := 1.0
		var max_z := 0.0
		for i in range(parts[offset],parts[offset+1]):
			min_z=minf(min_z,g._verts[i].z)
			max_z=maxf(max_z,g._verts[i].z)
		_check(max_z-min_z>0.012,"convex eye")
		_check(parts[offset+5]>parts[offset+4],"moving lid fold")
	var normals_ok := true
	for n: Vector3 in g._normals:
		normals_ok = normals_ok and n.is_normalized()
	_check(normals_ok,"all normals are unit length")

func _run() -> void:
	var stage := Stage.new()
	stage.size = Vector2(476,526)
	root.add_child(stage)
	stage.zoom(true)
	var actor := stage._model
	var peak: Array[int] = [0,0]
	for detail: bool in [false,true]:
		_sculpt(detail)
		for hood in 3:
			for cut in Appearance.OPTIONS.hair.size():
				var look := Appearance.preset(2)
				look.hair=cut
				look.hood=hood
				look.accessory=1
				actor.configure(look,detail)
				actor.set_years(71)
				for weapon: String in ["sword","axe","staff","bow"]:
					actor.equip(weapon)
					actor.pose(0.55,0.0,"attack",0.55)
					var triangles := 0
					for joint: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
						triangles+=joint.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3
					peak[int(detail)]=maxi(peak[int(detail)],triangles)
					_check(triangles<=(22000 if detail else 6500),"budget "+str([detail,hood,cut,weapon,triangles]))
				_check(actor._appearance==look,"appearance retained")
	var model := Appearance.preset(1)
	stage._elapsed=3.64
	stage.refresh(model,false)
	var head := actor._head as MeshInstance3D
	_check(head.get_blend_shape_value(0)>0.99,"blink")
	var mesh := head.mesh
	stage.refresh(model,true)
	_check(head.get_blend_shape_value(0)==0.0 and not stage.is_processing(),"reduced motion opens eyes")
	var rest := head.transform
	stage._elapsed=4.88
	stage._pose()
	_check(rest==head.transform,"no movement")
	stage.refresh(model,false)
	_check(head.transform!=rest and head.mesh==mesh,"glance without rebuild")
	stage.free()
	print("Portrait ",checks," checks, peak triangles ",peak,", ",errors," failures")
	quit(1 if errors else 0)
