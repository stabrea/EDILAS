extends SceneTree
## Rig budgets, independent rig state, pose timing and attachment points.
const Hero = preload("res://pilgrimage3d/hero.gd")
const Nutrition = preload("res://journey/nutrition.gd")
const Food = preload("res://pilgrimage3d/hero_food.gd")
const GRIP := Vector3(0,-0.076,0)
var count := 0
var failures := 0

func _initialize() -> void:
	_check.call_deferred()

func check(passed: bool, message: String) -> void:
	count += 1
	if not passed:
		failures += 1
		printerr("FAIL Hero ",message)

func _check() -> void:
	var hero := Hero.new()
	root.add_child(hero)
	var poses := 0
	var high := 0
	var low := 0
	for detailed: bool in [false,true]:
		for i in Hero.Appearance.PRESETS.size():
			var look := Hero.Appearance.preset(i)
			hero.equip("sword")
			hero.configure(look,detailed)
			var prior := hero._root
			hero.configure(look,detailed)
			check(hero._root==prior,"unchanged look retained")
			var nodes := hero.find_children("*","MeshInstance3D",true,false)
			var triangles := 0
			for m: MeshInstance3D in nodes:
				check(m.mesh.get_surface_count()==1,"one batch per joint")
				var data := m.mesh.surface_get_arrays(0)
				triangles += data[Mesh.ARRAY_INDEX].size()/3
				check(_finite(data[Mesh.ARRAY_VERTEX]) and _finite(data[Mesh.ARRAY_NORMAL]),"finite geometry")
			check(nodes.size()<=20,"draw budget")
			check(triangles<=(22000 if detailed else 6500),"body triangle budget")
			if detailed:
				high = maxi(high,triangles)
			else:
				low = maxi(low,triangles)
			for weapon: String in ["sword","axe","bow","staff"]:
				hero.equip(weapon)
				for action: String in ["idle","walk","guard","attack","chop","dodge","hit","death","jump","eat","fish","swim"]:
					for tick in 21:
						var phase := tick/20.0
						hero.pose(phase,1.0 if action=="walk" else 0.0,action,phase)
						check(hero._head.global_transform.is_finite() and hero._weapon.global_transform.is_finite(),"finite joint transforms")
						poses += 1
					check(hero._weapon.visible==(action not in ["eat","fish","swim"]),"free hands while carrying props")
			hero.equip("sword")
			hero.pose(0.0,0.0,"attack",0.55)
			var tip: Vector3 = hero._weapon.global_transform*(GRIP+Vector3.BACK*0.93)
			check(absf(tip.x)<0.2 and tip.z>1.45 and tip.y>0.8,"forward contact at impact")
			hero.pose(0.0,0.0,"fish",0.0)
			var rod: Vector3 = hero._hands[0].global_transform*GRIP
			check(rod.distance_to(Vector3(-0.145,1.04,0.32))<0.05,"hand meets fishing rod")
			hero.pose(0.0,0.0,"eat",0.5)
			check(hero._meal.dish.is_visible_in_tree() and hero._meal.utensil.is_visible_in_tree(),"meal in both hands")
			hero.set_fins(true)
			hero.pose(0.0,1.0,"swim",0.5)
			check(hero._fins.size()==2 and hero._fins[0].is_visible_in_tree(),"fins on both feet in water")
			hero.pose(0.0,0.0,"idle",0.0)
			check(not hero._meal.visible and not hero._fins[0].visible,"remove temporary attachments")
			hero.set_crouch(1.0)
			hero.pose(0.0,0.0,"idle",0.0)
			check(hero._head.global_position.y<0.92 and hero._knees[0].rotation.x>1.0,"duck below a high cut")
			hero.set_crouch(0.0)
			hero.pose(0.0,0.0,"idle",0.0)
			for boot: MeshInstance3D in hero._feet:
				var heel := boot.global_transform*Vector3(0,-0.111,0)
				check(absf(heel.y)<0.01,"feet touch ground")
	_meals(hero)
	hero.free()
	print("Hero ",count," checks ",poses," poses, peak body triangles ",low," playing / ",high," preview, ",failures," failures")
	quit(1 if failures else 0)

func _meals(hero: Hero) -> void:
	var serving := hero._meal
	var seen := {}
	for item: String in Nutrition.FILL:
		hero.set_meal(item)
		hero.pose(0.0,0.0,"eat",0.0)
		var first := serving.dish.mesh
		seen[serving.style] = true
		check(serving.item==item,"meal model "+item)
		check(serving.get_child_count()==2,"bounded serving mesh pool")
		check(serving.utensil.visible==(serving.style in [Food.Style.SOUP,Food.Style.PLATE]),"utensil matches "+item)
		for step in 21:
			var phase := step/20.0
			hero.pose(phase,0.55,"eat",phase)
			check(serving.dish.mesh==first and serving.dish.transform.is_finite(),"stable serving "+item)
			check(hero._hands[0].global_transform.is_finite() and hero._hands[1].global_transform.is_finite(),"finite grips "+item)
			if step==10:
				var mouth := hero._head.transform*Vector3(0,-0.094,0.124)
				var contact: Vector3
				match serving.style:
					Food.Style.DRINK:
						var lip := Vector3(0,0.084,-0.06) if item=="ale" else Vector3(0,0.098,-0.02)
						contact = serving.dish.transform*lip
					Food.Style.STICK:
						contact = serving.dish.transform*(Vector3.UP*0.255)
					Food.Style.HANDFUL:
						contact = serving.dish.position
					_:
						contact = serving.utensil.transform*Vector3(0,0,-0.135)
				check(contact.distance_to(mouth)<0.067 and contact.z>mouth.z,"food reaches just in front of lips "+item)
		hero.pose(0.8,0.0,"walk",0.0)
		check(not serving.is_visible_in_tree() and hero._weapon.visible,"meal hidden after "+item)
	check(seen.size()==5,"all serving styles exercised")
	hero.set_meal("unrecognized")
	hero.pose(0.0,0.0,"eat",0.5)
	check(serving.item=="stew" and serving.utensil.visible,"legacy meal fallback")
	hero.set_meal("skewer@2")
	hero.pose(0.0,0.0,"eat",0.5)
	check(serving.item=="skewer" and serving.style==Food.Style.STICK,"quality variant shares model")

func _finite(values: PackedVector3Array) -> bool:
	for vector: Vector3 in values:
		if not vector.is_finite():
			return false
	return true
