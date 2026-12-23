extends SceneTree
## Exercised without a session or player data. All transforms include each joint's parent.
const Figure = preload("res://pilgrimage3d/figures.gd")
const Citizens = preload("res://pilgrimage3d/figure_citizen.gd")
const Monsters = preload("res://pilgrimage3d/figure_monsters.gd")
const Atlas = preload("res://actors/atlas.gd")
const Species = preload("res://actors/species.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	_exercise.call_deferred()

func _test(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 10:
			printerr("FAIL ",detail)

func _exercise() -> void:
	var f := Figure.new()
	root.add_child(f)
	var people: Array = Atlas.PEOPLE+Atlas.STAFF+Atlas.GUESTS
	var limit := 0
	for id: String in people+Species.INDEX.keys():
		var enemy := Species.INDEX.has(id)
		_test((Monsters.FORMS if enemy else Citizens.CLOTHES).has(id),"Unmapped model: "+id)
		f.configure("wolf" if enemy else id,enemy,id if enemy else "")
		var count := 0
		for part: MeshInstance3D in f._joints.values():
			_test(part.mesh.get_surface_count()==1,"One surface per moving part: "+id)
			var data := part.mesh.surface_get_arrays(0)
			for attr: int in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL]:
				var valid := true
				for value: Vector3 in data[attr]:
					valid = valid and value.is_finite()
				_test(valid,"Finite geometry: "+id)
			count += part.mesh.surface_get_array_index_len(0)/3
		limit = maxi(limit,count)
		for action: String in ["idle","walk","windup","attack","guard","hit","eat","drink","death","sit"]:
			for frame: int in 15:
				f.pose(frame*0.1,1.0,action,frame/14.0)
				for part: MeshInstance3D in f._joints.values():
					_test(part.global_transform.is_finite(),id+" "+action+" "+part.name)
				if id=="patron0" and action in ["eat","drink"]:
					var spoon := action=="eat"
					var utensil: MeshInstance3D = f._joints.spoon if spoon else f._joints.cup
					var tip := utensil.global_transform*(Figure.SPOON_POINT if spoon else Figure.CUP_LIP)
					var contact: Vector3 = f._joints.wrist_r.global_transform*Figure.GRIP
					_test((utensil.global_transform*Figure.GRIP).distance_to(contact)<0.01,"Utensil in hand")
					if frame==7:
						_test(tip.distance_to(f._head.global_transform*Vector3(0,-0.077,0.208))<0.01,"Lip contact")
					elif frame in [0,14] and spoon:
						_test(tip.distance_to(Vector3(-0.015,0.927,0.527))<0.01,"Scoop from tavern bowl")
	f.free()
	print("Figures ",people.size()+Species.INDEX.size()," models, ",limit," max triangles, ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
