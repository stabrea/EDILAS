extends SceneTree
## Check the rendered material inputs, not a second copy of the gear rules.
const Builder = preload("res://pilgrimage3d/hero_mesh.gd")
const Pilgrim = preload("res://pilgrimage3d/hero.gd")
const Appearance = preload("res://actors/appearance.gd")
const TIPS := {
	"sword":Vector3(0,-0.076,0.930),
	"axe":Vector3(0,-0.214,0.658),
	"staff":Vector3(0,-0.076,0.900),
	"bow":Vector3(0,-0.201,0.550)
}
var checks := 0
var errors := 0
var shared: ShaderMaterial

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		printerr("FAIL equipment ",label)

func _has(samples: PackedVector2Array, expected: Vector2) -> bool:
	for sample: Vector2 in samples:
		if sample.distance_squared_to(expected)<0.00001:
			return true
	return false

func _finish(m: Mesh, expected: Array) -> void:
	_check(m.get_surface_count()==1,"mixed finishes remain a single draw")
	var material := m.surface_get_material(0) as ShaderMaterial
	if not shared:
		shared = material
	_check(material!=null and material==shared,"one material across outfits and weapons")
	var data := m.surface_get_arrays(0)
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	_check(uv.size()==data[Mesh.ARRAY_VERTEX].size(),"one material pair per vertex")
	for coating: Vector2 in expected:
		_check(_has(uv,coating),"finish "+str(coating))
	var idx: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var coherent := true
	for i in range(0,idx.size(),3):
		if uv[idx[i]]!=uv[idx[i+1]] or uv[idx[i]]!=uv[idx[i+2]]:
			coherent=false
			break
	_check(coherent,"no blending across gilded seams")

func _run() -> void:
	var actor := Pilgrim.new()
	root.add_child(actor)
	var peak: Array[int] = [0,0]
	for detail: bool in [false,true]:
		for outfit in Appearance.PRESETS.size():
			actor.configure(Appearance.preset(outfit),detail)
			var tunic := actor._body.get_node("Tunic") as MeshInstance3D
			_finish(tunic.mesh,[Builder.WOOL,Builder.HIDE,Builder.BRASS])
			_check((actor._head as MeshInstance3D).mesh.surface_get_material(0) is StandardMaterial3D,"face keeps natural finish")
			if outfit in [0,2]:
				_finish((actor._shoulders[1] as MeshInstance3D).mesh,[Builder.WOOL,Builder.IRON,Builder.BRASS])
			for item: String in TIPS:
				actor.equip(item)
				actor.pose(1.0,0.0,"attack",0.55)
				var profile := [Builder.HIDE,Builder.BRASS,Builder.GLASS]
				if item in ["axe","sword"]:
					profile.append(Builder.HONED)
					profile.append(Builder.IRON)
				_finish(actor._weapon.mesh,profile)
				var blade: PackedVector3Array = actor._weapon.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				var closest := INF
				for p: Vector3 in blade:
					closest = minf(closest,p.distance_to(TIPS[item]))
				_check(closest<0.001,"trail endpoint follows "+item)
				var count := 0
				for joint: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
					count += joint.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3
				peak[int(detail)] = maxi(peak[int(detail)],count)
				_check(count<=(22000 if detail else 6500),"joint budget "+str(count))
	actor.free()
	print("Equipment ",checks," checks, ",errors," failures, peak triangles ",peak)
	quit(1 if errors else 0)
