extends SceneTree
## Check the same runner, position, boot contacts, and clock on both sides of the door.
const Session = preload("res://core/session.gd")
const Field = preload("res://view/field.gd")
const Post = preload("res://community/porch_post.gd")
const Road = preload("res://world/southbank.gd")
const Archive = preload("res://core/archive.gd")
const ORIGIN := Vector2(Road.PLOTS.home-Road.OFFSET)
const SHIFT := Vector3(ORIGIN.x,0.,ORIGIN.y)
const DELTA := 1./60.
var game:=Session.new()
var field:=Field.new()
var checks:=0
var errors:=0

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func check(ok:bool,why:String)->void:
	checks+=1
	if ok:return
	errors+=1
	if errors<10:printerr("FAIL post ",why)

func tick()->void:
	game.s.elapsed+=DELTA
	field.refresh(game.s,{},"",Vector2i.ZERO,true,false)

func route()->void:
	var s:=game.s
	var last:=Post.stop(1439)
	var visited:={}
	for minute in 1440:
		s.minute=minute
		game.world.schedule(s)
		var at:Vector2i=game.world.lookup(Post.ID).p
		var tile:=game.world.tile(at)
		check(not tile.solid and tile.protected,"protected route "+str(at))
		check(at.distance_squared_to(last)<=1,"continuous shift")
		visited[at]=true
		last=at
	check(visited.size()==15 and visited.has(Post.PORCH) and visited.has(Post.DEPOT),"actual round trip")

func run()->void:
	root.size=Vector2i(1280,720)
	game.begin(1,1927,0,null,false)
	check(game.world.lookup(Post.ID).is_empty(),"absent from legacy streets")
	for seed_value in [1927,660,-126]:
		game.begin(1,seed_value,0)
		route()
	game.begin(1,1927,0)
	var s:=game.s
	s.pos=ORIGIN+Vector2(0.,5.79)
	s.minute=497
	s.story.gate_memory="spoon"
	game.world.schedule(s)
	var runner:=game.world.lookup(Post.ID)
	check(game.candidates().has(runner),"in reach")
	check(game.interact(runner)=="go:social:post","talk to Neri")
	check(game.social.panel(s,"post").body.contains("supper"),"remembers the signal")
	check(s.social.talk.get("neri",-1)==s.day,"recorded encounter")
	var saved:=Archive.new("test_post",true)
	check(saved.write(s),"save on street")
	var loaded:=saved.read_slot(1)
	check(loaded!=null and loaded.social.talk.get("neri",-1)==s.day,"met after load")
	field.use_3d=true
	root.add_child(field)
	field.bind(game.world,null,game.combat,game.craft,game.puzzle,game.cache_collected)
	tick()
	await process_frame
	var cast:=field._scene._cast
	check(cast._bodies.has(Post.ID),"present at farmhouse")
	if cast._bodies.has(Post.ID):
		var carrier:Node3D=cast._bodies.neri.actor
		var instance:=carrier.get_instance_id()
		var before:=var_to_bytes([s.flags,s.story,s.social])
		for i in 20:tick()
		check(before==var_to_bytes([s.flags,s.story,s.social]),"watching has no game rewards")
		s.minute=507
		game.world.schedule(s)
		for i in 8:tick()
		var boot:Node3D=carrier._joints.foot_l
		var start:=carrier.global_position
		var sole:=boot.global_position
		game.enter("home")
		check(s.mode=="room" and s.place=="home","entered")
		tick()
		check(cast._bodies.has(Post.ID) and cast._bodies.neri.actor.get_instance_id()==instance,"no duplicate or actor replacement at entry")
		if is_instance_valid(carrier) and not carrier.is_queued_for_deletion():
			check(start.distance_to(carrier.global_position+SHIFT)<.04,"keeps pace on entry")
			check(sole.distance_to(boot.global_position+SHIFT)<.19,"foot follows actor across rebased origin")
			check(not s.near(Post.ID) and game.interact(runner)=="","no selection through walls")
			for i in 56:tick()
			check(carrier.position.x>start.x-SHIFT.x+.4,"walk continues outside")
			check(carrier._head.global_position.y>1.32,"upright with satchel")
			var here:=carrier.global_position
			game.leave()
			tick()
			check(cast._bodies.has(Post.ID) and cast._bodies.neri.actor.get_instance_id()==instance,"same person on exit")
			check(carrier.global_position.distance_to(here+SHIFT)<.04,"no pop at exit")
	s.battle.aggro=true
	cast.hearth_sheathed=true
	tick()
	var hero:Node3D=cast.hero
	check(not hero._threat and hero._weapon.visible and not hero._weapon.transform.is_equal_approx(Transform3D.IDENTITY),"exploration leaves blade on back even when threatened")
	s.battle.aggro=false
	cast.hearth_sheathed=false
	cast.hearth_combat=true
	tick()
	check(hero._threat and hero._weapon.visible and hero._weapon.transform.is_equal_approx(Transform3D.IDENTITY),"draw sword before a threat")
	cast.hearth_combat=false
	cast.hearth_sheathed=true
	s.battle.swing=.15
	s.battle.swing_total=.2
	tick()
	check(hero._weapon.visible and hero._weapon.transform.is_equal_approx(Transform3D.IDENTITY),"finish an active strike")
	s.battle.swing=0.
	s.battle.guard=true
	tick()
	check(hero._weapon.visible and hero._weapon.transform.is_equal_approx(Transform3D.IDENTITY),"preserve active guard")
	field.free()
	print("South Road carrier ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)
