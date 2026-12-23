extends SceneTree
## A real in-memory route from the well to the new rear room and back.
const Session = preload("res://core/session.gd")
const Water = preload("res://journey/waterworks.gd")
const Bath = preload("res://journey/bath.gd")
const State = preload("res://core/state.gd")
const Room = preload("res://pilgrimage3d/bathhouse.gd")
const Archive = preload("res://core/archive.gd")
var errors:=0
var count:=0

func check(ok: bool,msg: String) -> void:
	count+=1
	if not ok:
		printerr("FAIL bath ",msg)
		errors+=1

func _initialize() -> void:
	run.call_deferred()

func archive(s: State) -> State:
	var db:=Archive.new("bath_check",true)
	var values: Dictionary={}
	for k: String in db._types:
		values[k]=s.get(k)
	return db._hydrate(db._encode(1,1,var_to_bytes(values)),1)

func run() -> void:
	var session:=Session.new()
	session.begin(1,1927,1)
	var s:=session.s
	var room:=Room.new()
	root.add_child(room)
	var bath: Bath=session.modules["bath"]
	room.sync(s,false)
	check(not room.visible and not s.flags.has(Bath.STORE),"not outdoors")
	check(bath.act(s,"bath:rain:0")=="" and not s.flags.has(Bath.STORE),"no remote use")
	s.pos=Vector2(3,2)
	check(session.interact(session.world.lookup("well"))=="go:story:water","ward first")
	session.water.act(s,"pail:draw:0")
	check(Water.stage(s)==Water.CARRY,"bucket carried")
	session.move_to("room","home",0,1,Vector2(-4,-2))
	check(session.back_room() and s.place=="bathhouse","enter washroom")
	check(s.pos==Vector2(0,3),"correct start")
	room.sync(s,false)
	check(room.visible and not room._float.visible,"empty cistern")
	var triangles:=0
	for child in room.get_children():
		if child is MeshInstance3D and child.mesh is ArrayMesh:
			var surface: Array=child.mesh.surface_get_arrays(0)
			triangles+=surface[Mesh.ARRAY_INDEX].size()/3
			var valid:=true
			for p: Vector3 in surface[Mesh.ARRAY_VERTEX]:
				if not p.is_finite(): valid=false
			check(valid,"finite "+child.name)
	check(triangles<28000,"triangle budget")
	check(bath.act(s,"bath:bucket:0")=="","no reach across room")
	s.pos=Vector2(-4,-1)
	check(session.interact(session.world.lookup("cold_cistern"))=="go:bath:cold_cistern","cistern route")
	check(bath.act(s,"bath:rain:0")=="","no dry fill")
	check(bath.act(s,"bath:bucket:0")=="close" and Bath.read(s).tank==1 and Water.stage(s)==Water.EMPTY,"pour from well")
	s.elapsed+=.582
	room.sync(s,false)
	check(room._pail.visible and room._pail.rotation.x< -1.4 and room._column.visible,"pail tips into cistern")
	check(bath.act(s,"bath:bucket:0")=="" and bath.act(s,"bath:bucket:1")=="","no replay")
	s.weather="rain"
	check(bath.panel(s,"cold_cistern").rows[0].id=="bath:rain:1","wet offer")
	check(bath.act(s,"bath:rain:1")=="close" and Bath.read(s).tank==2,"rain in")
	for i in 54:
		s.elapsed+=1./60.
		room.sync(s,false)
		check(room._spray.get_surface_count()==1 and room._float.visible,"collect rain")
	room.sync(s,true)
	check(room._spray.get_surface_count()==0 and room._float.position.y>1.1 and not room._pail.visible,"still cistern")
	check(bath.act(s,"bath:rain:2")=="","cap")
	s.pos=Vector2(0,-2)
	s.hp=72.
	s.stamina=64.
	check(session.interact(session.world.lookup("shower"))=="go:bath:shower","shower route")
	check(bath.act(s,"bath:shower:2")=="close" and Bath.bathing(s),"shower")
	check(bath.act(s,"bath:shower:3")=="","no second dose")
	check(s.hp==80 and s.stamina==80 and Water._record(s).day==s.day,"daily cap shared")
	var persisted:=archive(s)
	check(persisted!=null and Bath.read(persisted).tank==1 and not Bath.bathing(persisted),"load settled")
	for i in 125:
		s.elapsed+=1./60.
		room.sync(s,false)
		check(room._spray.get_surface_count()==1 and room._valve.transform.is_finite(),"drops")
	s.elapsed+=.4
	room.sync(s,false)
	check(not Bath.bathing(s) and room._spray.get_surface_count()==0,"done")
	check(bath.act(s,"bath:shower:3")=="close" and s.hp==80 and s.stamina==80,"repeat shower no recovery")
	s.pos=Vector2(-4,-1)
	check(bath.act(s,"bath:rain:4")=="" and Bath.read(s).tank==0,"rain once a day")
	s.day+=1
	check(bath.act(s,"bath:rain:4")=="close","another wet day")
	s.pos=Vector2(4,-1)
	var old_mesh:=room._cloth.mesh
	var herbs:=s.count("herb")
	check(bath.act(s,"bath:take:5")=="","no phantom herbs")
	check(bath.act(s,"bath:store:5")=="close" and s.count("herb")==herbs-1,"actual deposit")
	check(bath.act(s,"bath:store:5")=="","stale deposit")
	check(bath.act(s,"bath:take:6")=="close" and s.count("herb")==herbs,"withdraw")
	check(bath.act(s,"bath:linen:7")=="close","new towels")
	room.sync(s,false)
	check(old_mesh!=room._cloth.mesh,"towels change mesh")
	check(not bath.panel(s,"linen_cupboard").rows.is_empty(),"cupboard")
	s.flags[Bath.STORE]={"rev":3,"tank":"bad"}
	check(Bath.read(s).tank==0 and Bath.read(s).herbs==0,"bad optional fields")
	session.leave()
	check(s.mode=="room" and s.place=="home","exit leads home")
	room.sync(s,false)
	check(not room.visible,"room hidden")
	room.queue_free()
	await process_frame
	print("Bath ",count," checks, ",errors," failures. ",triangles," triangles")
	quit(1 if errors else 0)
