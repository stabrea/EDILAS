extends SceneTree
## Silhouettes reuse opaque geometry while the ward catches the edges.
const Guardian = preload("res://pilgrimage3d/arena_foes.gd")
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		printerr("FAIL guardian ",message)
		failures+=1

func _initialize() -> void:
	var guardian:= Guardian.new()
	for id: String in ["slime","kraken","wyrm","stone","harvest","blight","source","sovereign"]:
		guardian.configure(id)
		var triangles:=0
		var mesh_ids:=PackedInt64Array()
		var material := guardian._surface
		check(material.shader!=null and material.get_shader_parameter("grain")!=null,id+" relief")
		for piece: MeshInstance3D in guardian._shells:
			check(piece.mesh.get_surface_count()==1,id+" one surface per piece")
			mesh_ids.append(piece.mesh.get_instance_id())
			triangles+=piece.mesh.surface_get_array_index_len(0)/3
			if piece.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				check(piece.material_override==material,id+" shared pigment")
		check(triangles>=500 and triangles<18000,id+" triangle budget")
		print("Guardian ",id," ",triangles," triangles, ",mesh_ids.size()," surfaces")
		guardian.pose(1.2,"tell",0.90,2,0.0,false)
		var bright:=guardian._response.length()
		check(bright>0.0,id+" charged rim")
		if id=="kraken":
			var palette:Dictionary={}
			for tint: Color in guardian._core.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
				palette[tint.to_rgba32()]=true
			check(palette.size()>=30,"amber iris striations")
			check(guardian._core.scale.y<0.8 and guardian._arms.size()==8,"narrowed eye and eight arms")
			var mantle:=guardian._body.get_child(0) as MeshInstance3D
			for i in range(4,8):
				check(mantle.get_aabb().has_point(guardian._arms[i].position),"lower arm capsule attached")
		guardian.pose(1.2,"tell",0.90,2,0.0,true)
		check(guardian._response.length()<bright*0.3,id+" reduced flash")
		for motion: String in ["strike","rest","shift","stunned","death"]:
			guardian.pose(1.4,motion,0.34,2,0.35,false)
			for j in guardian._shells.size():
				var piece:=guardian._shells[j]
				check(piece.mesh.get_instance_id()==mesh_ids[j] and piece.material_overlay==null,id+" stable mesh and single pass")
		guardian.pose(0.0,"ready",0.0,1,0.0,false)
		check(guardian._response==Vector3.ZERO,id+" no residual light")
	guardian.free()
	print("Guardian finish ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
