extends SceneTree
## Compare the presented room with the actual walkable clinic, with no saves.
const State = preload("res://core/state.gd")
const Clinic = preload("res://pilgrimage3d/clinic.gd")
const Rooms = preload("res://world/rooms.gd")
var checks:=0
var errors:=0

func check(ok:bool,reason:String) -> void:
	checks+=1
	if not ok:
		if errors<10: printerr("FAIL clinic ",reason)
		errors+=1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var s:=State.new()
	s.place="clinic"
	s.mode="room"
	s.pos=Vector2(0,3)
	var room:=Rooms.new(s)
	var anchors:=["ward_bed","clinic_desk","apothecary"]
	check(room.anchors.size()==4,"three workstations and exit")
	for i:int in 3:
		var at:Vector3=Clinic.POSTS[i]
		var p:=Vector2i(int(at.x),int(at.z))
		check(room.anchors[i+1].id==anchors[i] and room.anchors[i+1].p==p and room.cells[p].solid,"station anchored")
	check(room.anchors[0].p==Vector2i(0,4) and not room.cells[Vector2i(0,4)].solid,"walkable stairs")
	var before:=Time.get_ticks_usec()
	var ward:=Clinic.new()
	ward.sync(s,false)
	var build:=Time.get_ticks_usec()-before
	before=Time.get_ticks_usec()
	var copy:=Clinic.new()
	copy.sync(s,false)
	var cached:=Time.get_ticks_usec()-before
	var models:=ward.find_children("*","MeshInstance3D",true,false)
	var tris:=0
	for m:MeshInstance3D in models:
		var other:=copy.get_node(ward.get_path_to(m)) as MeshInstance3D
		check(m.mesh==other.mesh and m.mesh.get_surface_count()==1,"shared batch "+m.name)
		var arr:=m.mesh.surface_get_arrays(0)
		var pos:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
		var normal:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
		tris+=int(arr[Mesh.ARRAY_INDEX].size()/3)
		var okay:=not pos.is_empty() and pos.size()==normal.size()
		var clear:=true
		var nearest:=Vector3.ZERO
		for j:int in pos.size():
			if not pos[j].is_finite() or not normal[j].is_finite() or normal[j].is_zero_approx():okay=false
			if m.name in [&"Walls",&"StainedGlass"] and pos[j].y>.16 and absf(pos[j].x)<6.08 and absf(pos[j].z)<4.08:
				clear=false
				nearest=pos[j]
		check(okay,"finite "+m.name)
		check(clear,"back wall clear "+str(nearest))
	check(models.size()<=20 and tris<42000,"budget "+str([models.size(),tris]))
	var slab:=ward.get_node("Floor") as MeshInstance3D
	var bounds:=slab.mesh.get_aabb()
	check(bounds.end.y<.115,"safe threshold")
	for cell:Vector2i in room.cells:
		check(bounds.has_point(Vector3(cell.x,0,cell.y)),"floor coverage")
	var start:=ward._nurse_hand.position
	var blink:=false
	var busy:=false
	var drop:=false
	var first:float=ward._beams.material_override.albedo_color.a
	var initial:=var_to_bytes([s.flags,s.craft,s.bag,s.hp])
	before=Time.get_ticks_usec()
	for i:int in 300:
		s.elapsed=i/30.0
		ward.sync(s,false)
		var wrist:Vector3=ward._nurse_hand.transform*(Vector3.UP*Clinic.NURSE_GRIP+Vector3.RIGHT*.054)
		var end:Vector3=ward._nurse_fore.transform*(Vector3.UP*.316)
		check(wrist.distance_to(end)<.001,"hand contact "+str(wrist.distance_to(end)))
		var offset:=ward._nurse_hand.position-Clinic.NURSE_BOWL
		check(Vector2(offset.x,offset.z).length()<.066,"pestle above bowl")
		busy=busy or ward._nurse_hand.position.distance_to(start)>.10
		blink=blink or ward._nurse_lids.visible
		drop=drop or not ward._drop.visible
	var usecs:=Time.get_ticks_usec()-before
	check(busy and blink and drop,"full cycle")
	check(copy._nurse_hand.position==start,"separate actors")
	s.minute=1300
	ward.sync(s,false)
	check(ward._beams.material_override.albedo_color.a<first and not ward._motes.visible,"moonlight")
	check(copy._beams.material_override.albedo_color.a==first,"separate light")
	s.minute=630
	s.weather="storm"
	ward.sync(s,false)
	check(ward._beams.material_override.albedo_color.a<first,"storm")
	ward.sync(s,true)
	var nodes:=ward.find_children("*","Node3D",true,false)
	var still:Array[Transform3D]=[]
	for child:Node3D in nodes:still.append(child.transform)
	s.elapsed+=2.3
	ward.sync(s,true)
	for i:int in nodes.size():check(nodes[i].transform==still[i],"reduced motion "+str(nodes[i].name))
	check(not ward._motes.visible and not ward._drop.visible,"reduced particles")
	s.pos=Vector2(-1,-3)
	ward.sync(s,false)
	check(ward._nurse_head.rotation.y<-.6,"looks at visitor")
	check(initial==var_to_bytes([s.flags,s.craft,s.bag,s.hp]),"no simulation mutation")
	ward.free()
	copy.free()
	_wiring()
	print("Clinic art ",checks," checks, ",errors," failures, ",tris," triangles, ",models.size()," batches. Build ",build," us, cache ",cached," us, sync ",usecs/300.0," us.")
	quit(1 if errors else 0)

func _wiring() -> void:
	var game:=preload("res://core/session.gd").new()
	game.begin(1,1927,1)
	check(game.cross("clinic"),"cross into infirmary")
	var field:=preload("res://view/field.gd").new()
	field.use_3d=true
	root.add_child(field)
	field.bind(game.world,null,game.combat,game.craft,game.puzzle,game.cache_collected)
	field.refresh(game.s,{},"",Vector2i.ZERO,true,false)
	var view:=field._scene
	check(view._dressing is Clinic and view._ground.is_empty(),"district view owns clinic geometry")
	for anchor:Vector3 in Clinic.POSTS:
		var visitor:=Vector2(anchor.x,anchor.z+1)
		game.s.pos=visitor
		field.refresh(game.s,{},"",Vector2i.ZERO,true,false)
		var rect:=Rect2(Vector2.ZERO,view.size)
		var worktop:=view.camera.unproject_position(anchor+Vector3.UP*.83)
		check(rect.has_point(worktop),"worktop framed")
		check(rect.has_point(view.camera.unproject_position(anchor+Vector3.UP*1.92)),"operator framed")
		check(field.unproject(field.project(visitor)).distance_to(visitor)<.01,"visitor projection")
	game.move_to("field","",0,1,Vector2.ZERO)
	field.refresh(game.s,{},"",Vector2i.ZERO,true,false)
	check(not view._dressing is Clinic,"normal view restored after exit")
	field.free()
