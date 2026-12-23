extends SceneTree
## Growth geometry and two independent views. No records opened.
const Trees = preload("res://pilgrimage3d/trees.gd")
const Builder = preload("res://pilgrimage3d/tree_builder.gd")
var errors := 0
var checks := 0

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		printerr("FAIL canopy ",label)
		errors+=1

func _initialize() -> void:
	var first := Trees.new()
	var second := Trees.new()
	var atlas := first._canopy.get_shader_parameter("sprigs") as ImageTexture
	check(atlas!=null and atlas.get_size()==Vector2(96,96),"shared sprig texture")
	var max_tri := 0
	for region: int in 7:
		for kind: String in ["tree","bush"]:
			for form: int in (7 if kind=="tree" else 3):
				var mesh := Builder.new().build(kind,region,form)
				var id := "%s %d/%d" % [kind,region,form]
				var data := mesh.surface_get_arrays(0)
				var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
				var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
				var tex: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
				var finite := true
				var mapped := true
				var broad := 0
				var pine := 0
				for i: int in vertices.size():
					if not vertices[i].is_finite() or not normals[i].is_finite() or normals[i].length_squared()<0.94: finite=false
					if tex[i].x>1.5: pine+=1
					elif tex[i].x>=0: broad+=1
				for i in range(0,tex.size(),3):
					if tex[i].x<0:
						if tex[i]!=tex[i+1] or tex[i]!=tex[i+2]: mapped=false
					elif absf((tex[i+1]-tex[i]).cross(tex[i+2]-tex[i]))<0.99:
						mapped=false
				check(mapped,"solid boundaries and sprig coverage "+id)
				var evergreen := kind=="tree" and region in [0,1] and form in [1,4]
				check(finite and mesh.get_surface_count()==1,"finite single batch "+id)
				check((pine>0 and broad==0) if evergreen else (broad>0 and pine==0),"sprays "+id)
				check(vertices.size()<=3*(2400 if kind=="tree" else 850),"mobile triangles "+id)
				check(mesh.get_aabb().end.y<(4.86 if kind=="tree" else 1.05),"bounds "+id)
				max_tri = maxi(max_tri,vertices.size()/3)
	var tree := first.make("tree",1927,0)
	var twin := second.make("tree",1927,0)
	var growth := tree.get_node("Growth") as MeshInstance3D
	var other := twin.get_node("Growth") as MeshInstance3D
	check(growth.mesh==other.mesh and growth.transform==other.transform,"repeatable mesh and transform")
	check(growth.get_meta("roots").get_aabb().end.y<0.8 and growth.mesh==growth.get_meta("crown"),"cutaway meshes")
	var ink := growth.material_override as ShaderMaterial
	var separate := other.material_override as ShaderMaterial
	check(ink!=separate and ink.get_shader_parameter("sprigs")==separate.get_shader_parameter("sprigs"),"shared atlas with independent wind")
	second.sync(12,true)
	first.sync(6.5,false)
	check(ink.get_shader_parameter("breeze")==Vector2(6.5,1) and separate.get_shader_parameter("breeze")==Vector2.ZERO,"simulation time")
	first.sync(6.5,true)
	check(ink.get_shader_parameter("breeze")==Vector2.ZERO,"quiet pose")
	tree.free()
	twin.free()
	print("Canopy ",checks," checks, ",errors," failures, largest mesh ",max_tri," triangles")
	quit(1 if errors else 0)
