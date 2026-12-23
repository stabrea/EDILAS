extends SceneTree
const Market = preload("res://pilgrimage3d/rainmarket.gd")
const State = preload("res://core/state.gd")
var failures := 0

func expect(valid:bool,label:String) -> void:
	if not valid:
		failures+=1
		printerr("FAIL Rainmarket ",label)

func _initialize() -> void:
	create_timer(3.0).timeout.connect(quit.bind(1))
	run.call_deferred()

func run() -> void:
	var s := State.new()
	var scene := Market.new()
	root.add_child(scene)
	for key:String in ["Bakery","BusStop","Workshop"]:
		var target:Vector3 = {"Bakery":Vector3(-4,0,-2),"BusStop":Vector3(0,0,-3),"Workshop":Vector3(4,0,-2)}[key]
		expect(scene.get_node(key).position==target,key+" station")
	var count := 0
	var tris := 0
	for part:MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		for layer in part.mesh.get_surface_count():
			count+=1
			var arrays := part.mesh.surface_get_arrays(layer)
			var positions:PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals:PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var ids:PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			tris += ids.size()/3
			var bad := 0
			# Keep knee and shoulder clearance around every walkable cell.
			# Project the static architecture into district coordinates.
			if part.name=="Structure":
				var occlusions := 0
				for local:Vector3 in positions:
					var point := part.global_transform*local
					if point.y<.06 or point.y>1.68: continue
					if absf(point.x)<6.24 and absf(point.z)<4.24: occlusions+=1
				expect(occlusions==0,str(part.get_path())+" walkable intrusion "+str(occlusions))
			for i in range(0,ids.size(),3):
				var a := positions[ids[i]]
				var b := positions[ids[i+1]]
				var c := positions[ids[i+2]]
				var n := (b-a).cross(c-a)
				if not n.is_finite() or n.length_squared()<=0 or not normals[ids[i]].is_finite(): bad+=1
			expect(bad==0,str(part.get_path())+" invalid faces "+str(bad))
	print("Rainmarket ",tris," triangles across ",count," surfaces")
	expect(tris<=50000 and count<=30,"geometry budget")
	s.minute=720
	scene.sync(s,false)
	var midday := scene._lamps[0].light_energy
	expect(not scene._sign.visible and not scene._lamps[2].visible,"unlit shelter")
	s.minute=1290
	s.flags.market_lights=true
	scene.sync(s,false)
	expect(scene._sign.visible and scene._lamps[2].visible,"lights restored")
	expect(scene._lamps[0].light_energy>midday,"evening lamps brighten")
	var front:Node3D = scene.bus.get_node("FrontDoor")
	var aft:Node3D = scene.bus.get_node("AftDoor")
	var static_front := front.transform
	var static_aft := aft.transform
	var farthest := 0.
	for i in 360:
		s.elapsed=i*.05
		scene.sync(s,false)
		expect(is_equal_approx(scene.bus.position.z,-6.65),"bus lane")
		farthest=maxf(farthest,absf(scene.bus.position.x))
		if absf(scene.bus.position.x)>.1:
			expect(front.position.x-aft.position.x<.65,"doors closed in motion")
		if Market.boarding(s,false):
			expect(front.position.x-aft.position.x>1.85,"doors open for boarding")
			expect(is_zero_approx(scene.bus.position.x),"door at stop")
		scene.sync(s,true)
		expect(Market.boarding(s,true) and is_zero_approx(scene.bus.position.x),"reduced")
		expect(front.transform==static_front and aft.transform==static_aft,"still doors")
		expect(scene._wet.get_shader_parameter("elapsed")==0.0,"still water")
	expect(farthest>26.0,"bus travels off camera")
	var other := Market.new()
	expect(scene.get_node("Paving/Structure").mesh==other.get_node("Paving/Structure").mesh,"shared mesh")
	expect(scene._wet!=other._wet,"independent water clock")
	other.free()
	scene.free()
	print("Rainmarket failures ",failures)
	quit(1 if failures else 0)
