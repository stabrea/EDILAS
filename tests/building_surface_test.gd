extends SceneTree
## Check the baked stream used by house_finish without opening a record.
const Buildings = preload("res://pilgrimage3d/buildings.gd")
const Finish = Buildings.Finish
var checks := 0
var failures := 0

func expect(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL house finish ",label)

func _initialize() -> void:
	var shared: Material
	for kind: String in ["home","shop","tavern","town"]:
		var house := Buildings.make({"art":kind}) as MeshInstance3D
		var mesh := house.mesh
		if shared == null:
			shared = mesh.surface_get_material(0)
			var material := shared as ShaderMaterial
			expect(material.shader == preload("res://pilgrimage3d/house_finish.gdshader"),"finish attached")
			var grain := material.get_shader_parameter("grain") as Texture2D
			expect(grain != null and grain.get_width()==96 and grain.get_height()==96,"shared grain")
		var tags := {}
		for index: int in 2:
			expect(mesh.surface_get_material(index)==shared,kind+" shared finish")
			var data := mesh.surface_get_arrays(index)
			var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
			var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
			var ids: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			var invalid := 0
			var posts := 0
			for i in range(0,ids.size(),3):
				var a := ids[i]
				var b := ids[i+1]
				var c := ids[i+2]
				var tag := roundi(colors[a].a*8.0)
				tags[tag] = true
				if colors[b].a!=colors[a].a or colors[c].a!=colors[a].a:
					invalid += 1
				if (tag in [Finish.GLASS,Finish.LAMP]) != (index==1):
					invalid += 1
				if tag==Finish.WOOD and uv[b].x>1.5 and uv[b].y<.16:
					posts += 1
				if tag==Finish.GLASS and absf((uv[b]-uv[a]).cross(uv[c]-uv[a]))<.99:
					invalid += 1
			expect(invalid==0,kind+" material boundaries and pane mapping")
			if index==0:
				expect(posts>0,kind+" grain follows uprights")
		for tag: int in Finish.values():
			expect(tags.has(tag),kind+" finish "+str(tag))
		house.free()
	print("House surface checks ",checks," failures ",failures)
	quit(1 if failures else 0)
