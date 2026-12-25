extends SceneTree
const State=preload("res://core/state.gd")
const Market=preload("res://pilgrimage3d/beast_market.gd")
const Council=preload("res://community/briar_council.gd")
const Family=preload("res://pilgrimage3d/briar_family.gd")
var errors:=0
var checks:=0

func check(pass_test:bool,note:String) -> void:
	checks+=1
	if not pass_test:
		printerr("FAIL Briar family ",note)
		errors+=1

func _initialize() -> void:
	for choice:String in Council.VALID:
		var s:=State.new()
		s.mode="room"
		s.place="beast_market"
		var court:=Market.new()
		court.sync(s,false)
		check(court._family==null,"no grant")
		s.flags[Council.KEY]={"day":1,"keeper":choice,"heard":3,"last":1}
		var before:=s.flags.duplicate(true)
		s.elapsed=2.0
		court.sync(s,false)
		var pair:=court._family
		var cloth:=pair.parent.material_override as ShaderMaterial
		var legs:Vector2=cloth.get_shader_parameter("stride")
		check(legs.length()>.9,"walking steps")
		var pos:=pair.parent.position
		var kit:=pair.child.position
		var target:=0 if choice=="healing" else 2
		var post:Vector3=Market.POSTS[target]
		s.elapsed=6.0
		court.sync(s,false)
		check(pair.parent.position.distance_to(post)<1.5 and pair.child.position.distance_to(post)<1.9,"right post")
		check(pos.distance_to(pair.parent.position)>4 and kit.distance_to(pair.child.position)>4,"family arrives")
		check(cloth.get_shader_parameter("stride")==Vector2.ZERO,"feet plant at the counter")
		var apart:=pair.parent.position-pair.child.position
		check(absf(apart.x-apart.z)>.70,"separate silhouettes at the counter")
		var origin:=pair.parcel.position
		check(origin.distance_to(post+Vector3.UP)<.75,"gift at giver")
		s.elapsed=6.8
		court.sync(s,false)
		check(pair.parcel.position.distance_to(origin)>.1,"transfer")
		check(pair.parcel.mesh==Market._parts["Dressings" if target==0 else "OrchardPair"],"matching handout")
		check(court._fruit.mesh==Market._parts["BoundWrist"] if target==0 else (court._folk[2].transform*court._fruit.position).x< -3,"other petitioner works")
		var adult:=pair.parent.mesh
		var count:=court.find_children("*","MeshInstance3D",true,false).size()
		var peak:=0
		var tris:=0
		for i in 140:
			s.elapsed=i*.1
			court.sync(s,false)
			if i>=73:check(pair.parcel.position.is_equal_approx(pair.parent.transform*Family.GRIP),"gift travels in hands")
			var draws:=0
			var budget:=0
			for piece:MeshInstance3D in court.find_children("*","MeshInstance3D",true,false):
				if piece.visible:
					draws+=1
					budget+=piece.mesh.surface_get_array_index_len(0)/3
			peak=maxi(draws,peak)
			tris=maxi(tris,budget)
		print(choice," visible surfaces ",peak," triangles ",tris)
		check(peak<=24 and tris<45000,"court draw budget")
		check(pair.parent.position.z>7 and pair.child.position.z>7,"depart along bridge")
		check(count==court.find_children("*","MeshInstance3D",true,false).size(),"stable surfaces")
		check(s.flags==before and s.count("apple")==0 and s.count("poultice")==0,"player share untouched")
		s.day=2
		court.sync(s,true)
		check(pair.parent.mesh!=adult,"different household")
		var still:=[pair.parent.transform,pair.child.transform,pair.parcel.transform,court._fruit.transform]
		s.elapsed+=32
		court.sync(s,true)
		check(still==[pair.parent.transform,pair.child.transform,pair.parcel.transform,court._fruit.transform],"quiet display")
		s.day=8
		court.sync(s,false)
		check(not pair.visible and court._fruit.mesh==Market._parts["Apple"],"term expires")
		s.elapsed=80.0
		s.flags[Council.KEY]={"day":8,"keeper":choice,"heard":3,"last":0}
		s.set_meta(Council.MOMENT,s.elapsed)
		court.sync(s,false)
		check(not pair.visible,"wait for ceremony")
		s.elapsed+=2.5
		court.sync(s,false)
		check(pair.visible and pair.parent.position.z>7,"first family after renewal")
		court.free()
	print("Briar family ",checks," checks ",errors," failures")
	quit(1 if errors else 0)
