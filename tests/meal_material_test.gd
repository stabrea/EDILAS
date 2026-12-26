extends SceneTree
## Plate meshes are shared between the serving board, the pantry and the
## pilgrim's hands. The individual bite changes only at defined contacts.
const Kitchen = preload("res://pilgrimage3d/kitchen_dishes.gd")
const Food = preload("res://pilgrimage3d/hero_food.gd")
const Geometry = preload("res://pilgrimage3d/hero_mesh.gd")
var passed := 0
var failed := 0

func check(valid: bool, label: String) -> void:
	if valid:
		passed+=1
	else:
		failed+=1
		printerr("FAIL meal ",label)

func hand(_id: int,_at: Vector3,_orientation: Basis,_weight: float) -> Vector3:
	return Vector3.ZERO

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	var dish:=Food.new()
	var geo:=Geometry.new()
	var faces:Dictionary={}
	var material:StandardMaterial3D
	var peak:=0
	for id: String in Kitchen.KINDS:
		var surface:=Kitchen.make(id)
		var tris := surface.surface_get_array_index_len(0)/3
		peak=maxi(tris,peak)
		print(id," ",tris)
		check(tris<=2700,"triangle limit "+id)
		check(surface.get_surface_count()==1 and Kitchen.make(id+"@2")==surface,"one surface per recipe "+id)
		var batch:=surface.surface_get_arrays(0)
		var positions:PackedVector3Array=batch[Mesh.ARRAY_VERTEX]
		var uv:PackedVector2Array=batch[Mesh.ARRAY_TEX_UV]
		check(positions.size()==uv.size() and not uv.is_empty(),"full UV stream "+id)
		if not material:
			material=surface.surface_get_material(0)
		check(material!=null and material==surface.surface_get_material(0),"shared material "+id)
		var zones:Dictionary={}
		var valid:=true
		for p:Vector2 in uv:
			if not p.is_finite() or not Rect2(0,0,1,1).has_point(p):valid=false
			zones[int(p.x*2)+2*int(p.y*2)]=true
		check(valid and zones.has(0) and zones.size()>=2,"ceramic and food tiles "+id)
		if id in ["stew","tide_chowder","root_glaze","feast","dusk_fillet","sunrise_roast"]:
			check(zones.has(1) and zones.has(3),"wet and fresh tiles "+id)
		var stamp:=hash(positions)
		check(not faces.has(stamp),"distinct shape "+id)
		faces[stamp]=true
		dish.prepare(geo,id+"@1")
		if id=="fire_ribs":
			check(dish.style==Food.Style.STICK and not dish.utensil.visible,"rack eaten on skewer")
			continue
		check(dish.dish.mesh==surface and dish.utensil.visible,"cooking and eating share geometry "+id)
		check(dish._loaded.surface_get_array_index_len(0)>dish._empty.surface_get_array_index_len(0),"visible bite "+id)
		var mouth:=Vector3(0,.64,.12)
		for i: int in 31:
			var t:=float(i)/30.
			dish.present(t,mouth,hand)
			check(dish.utensil.mesh==(dish._loaded if t>=.15 and t<.59 else dish._empty),"bite timing "+id)
			check(dish.dish.mesh==surface and dish.dish.transform.is_finite(),"pose "+id)
			if i==15:
				check((dish.utensil.transform*Vector3(0,0,-.135)).distance_to(mouth)<.04,"food reaches lips "+id)
		dish.prepare(geo,"ale")
		check(not dish.utensil.visible and dish.utensil.mesh==null,"drink clears cutlery "+id)
	check(material.albedo_texture!=null and material.roughness_texture==material.albedo_texture,"shared color and roughness tile")
	check(material.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED,"opaque plate")
	dish.free()
	print("Meal surfaces ",passed," passed, ",failed," failed. Peak ",peak," triangles.")
	quit(int(failed>0))
