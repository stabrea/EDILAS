extends SceneTree
## Synthetic state and scene graph only. No player record is opened.
const Rooms = preload("res://world/rooms.gd")
const State = preload("res://core/state.gd")
const Market = preload("res://pilgrimage3d/beast_market.gd")
var total := 0
var failed := 0

func check(ok:bool,label:String) -> void:
	total+=1
	if not ok:
		failed+=1
		printerr("FAIL beast court ",label)

func _initialize() -> void:
	var s:=State.new()
	s.mode="room"
	s.place="beast_market"
	s.pos=Vector2(0,3)
	var logical:=Rooms.new(s)
	check(logical.anchors.size()==4 and logical.start==s.pos,"three posts and exit on the actual district")
	for i:int in Market.POSTS.size():
		var point:Vector3=Market.POSTS[i]
		var cell:=Vector2i(int(point.x),int(point.z))
		check(logical.cells[cell].solid and logical.anchors[i+1].p==cell,"actor on actual collision anchor")
	check(logical.anchors[0].p==Vector2i(0,4) and not logical.cells[Vector2i(0,4)].solid,"way home")
	var before:=Time.get_ticks_usec()
	var scene:=Market.new()
	scene.sync(s,false)
	var built:=Time.get_ticks_usec()-before
	before=Time.get_ticks_usec()
	var copy:=Market.new()
	copy.sync(s,false)
	var cached:=Time.get_ticks_usec()-before
	var models:=scene.find_children("*","MeshInstance3D",true,false)
	var triangles:=0
	for m:MeshInstance3D in models:
		var other:=copy.get_node_or_null(scene.get_path_to(m)) as MeshInstance3D
		check(other!=null and other.mesh==m.mesh,"shared meshes "+str(m.name))
		check(m.mesh.get_surface_count()==1 and m.mesh.get_aabb().size.is_finite(),"one nonempty batch")
		var data:=m.mesh.surface_get_arrays(0)
		var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
		var ids:PackedInt32Array=data[Mesh.ARRAY_INDEX]
		triangles+=ids.size()/3
		var valid:=not ids.is_empty() and vertices.size()==normals.size()
		for j:int in vertices.size():
			if not vertices[j].is_finite() or not normals[j].is_finite() or normals[j].is_zero_approx():valid=false
		check(valid,"finite geometry "+str(m.name))
		if m.name in [&"Arcade",&"Lanterns",&"Boughs"]:
			var free:=true
			for vertex: Vector3 in vertices:
				if vertex.y>.12 and absf(vertex.x)<6.24 and absf(vertex.z)<4.24:
					free=false
					break
			check(free,"walls, trees and goods off walking lanes "+str(m.name))
	check(models.size()<=24 and triangles<45000,"mobile budget")
	var paving:=scene.get_node("Paving") as MeshInstance3D
	var bounds:=paving.mesh.get_aabb()
	check(bounds.end.y<.15,"flat accessible walkway")
	for row:int in range(-4,5):
		for col:int in range(-6,7):
			check(bounds.has_point(Vector3(col,0,row)),"paved cell")
	var base:=scene._fruit.position
	var torso:=scene._heads[2].transform
	var bird:=scene._swallows.position
	var arc:=base.y
	var blink:=false
	before=Time.get_ticks_usec()
	for frame:int in 240:
		s.elapsed=frame/30.0
		scene.sync(s,false)
		arc=maxf(arc,scene._fruit.position.y)
		blink=blink or scene._lids[0].visible
		for index:int in 3:
			var merchant:=scene._folk[index]
			var pos:Vector3=Market.POSTS[index]
			check(absf(merchant.position.x-pos.x)+absf(merchant.position.z-pos.z)<.001,"collision anchor unchanged")
			check(merchant.transform.is_finite() and scene._heads[index].transform.is_finite(),"finite poses")
	var micros:=Time.get_ticks_usec()-before
	check(arc>base.y+.5,"apple toss")
	var at_hand:=scene._arms[2].transform*Vector3(.07,-.16,.4)+Vector3.UP*.117
	check(scene._fruit.position.distance_to(at_hand)<.001 or scene._fruit.position.y>at_hand.y,"supported apple")
	check(blink and scene._heads[2].transform!=torso,"lids and face animation")
	check(scene._swallows.position!=bird and scene._swallows.visible,"swift flight")
	check(scene._folk[1].get_node_or_null("Sunseed")!=null and scene._fruit.visible and scene._owlet.visible,"trade props available")
	check(models.size()==scene.find_children("*","MeshInstance3D",true,false).size(),"stable node count")
	scene.sync(s,true)
	var pieces:=scene.find_children("*","Node3D",true,false)
	var quiet:Array[Transform3D]=[]
	for node:Node3D in pieces:quiet.append(node.transform)
	s.elapsed+=30.0
	scene.sync(s,true)
	for j:int in pieces.size():check(pieces[j].transform==quiet[j],"still reduced motion")
	check(not scene._swallows.visible,"quiet sky")
	var looking:=scene._heads[1].rotation
	s.pos=Vector2(-1,-3)
	scene.sync(s,false)
	check(scene._heads[1].rotation.y<looking.y-.1,"queen turns to visitor")
	check(copy._fruit.position==base and copy._swallows.position==bird,"isolated transforms")
	print("Beast market ",total," checks, ",failed," failures. ",models.size()," surfaces, ",triangles," triangles. Build ",built," us, cache ",cached," us, animation ",micros/240.0," us.")
	scene.free()
	copy.free()
	quit(1 if failed else 0)
