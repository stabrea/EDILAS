extends SceneTree
## Never touches a save directory. Round trips go through the archive's own
## validators and variant encoder, and all effects use their original meshes.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const State = preload("res://core/state.gd")
const Water = preload("res://journey/waterworks.gd")
const Well = preload("res://pilgrimage3d/waterworks.gd")
const Hero = preload("res://pilgrimage3d/hero.gd")
var game := Session.new()
var water := Water.new()
var art := Well.new()
var hero := Hero.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool,msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL water ",msg)

func restored(s: State) -> State:
	var vault := Archive.new("test_water",true)
	var data := {}
	for key: String in vault._types:
		data[key] = s.get(key)
	var encoded := vault._encode(s.slot,1,var_to_bytes(data))
	return vault._hydrate(encoded,s.slot)

func tick(route: String,n: int,quiet:=false) -> void:
	var s := game.s
	for k: int in n:
		hero.position = Vector3(s.pos.x,0,s.pos.y)
		hero.pose(s.elapsed,0.0,"idle",0.)
		art.sync(s,game.world,route,1.0/60.0,quiet)
		art.pose(hero,s)
		expect(hero._hands[1].global_transform.is_finite() and hero._hands[0].global_transform.is_finite(),"hands finite")
		if art.visible:
			expect(art._bucket.global_transform.is_finite() and art._rag.global_transform.is_finite(),"animated meshes finite")

func run() -> void:
	root.add_child(art)
	root.add_child(hero)
	hero.configure(Hero.Appearance.preset(0),false)
	game.begin(1,1927,1)
	var s := game.s
	s.pos = Vector2(3,2)
	var flags := s.flags.duplicate(true)
	expect(not Water.near_well(s),"quest takes precedence")
	water.act(s,"pail:draw:0")
	expect(s.flags==flags,"early draw cannot disturb quest")
	expect(game.interact(game.world.lookup("well"))=="go:story:water" and Water.near_well(s),"original water encounter")
	expect(game.interact(game.world.lookup("well"))=="go:water:well" and game.modules.get("water")==game.water,"second visit uses household well")
	water = game.water
	var quest := s.story.duplicate(true)
	var bag := s.bag.duplicate(true)
	expect(water.panel(s,"well").rows[0].id=="pail:draw:0","draw button")
	tick("water:well",1)
	expect(art.active and art.at_well and art._head.visible and not art._contents.visible,"open well")
	s.stamina=1.
	water.act(s,"pail:draw:0")
	expect(Water.stage(s)==Water.EMPTY and s.stamina==1.,"no overdraw")
	s.stamina=33.
	water.act(s,"pail:draw:0")
	water.act(s,"pail:draw:0")
	expect(s.stamina==29. and Water.stage(s)==Water.CARRY,"single lift")
	tick("water:well",25)
	expect(art._bucket.position.y<.22 and art._line.scale.y>.60,"bucket descends")
	tick("water:well",28)
	expect(art._contents.visible and art._spray.get_surface_count()==1,"water droplets")
	tick("water:well",57)
	expect(art._bucket.position.y>.72 and art._line.scale.y<.19,"bucket lifted")
	tick("",1)
	expect(not art.active and not art.at_well and art._bucket.visible,"carried home")
	var grip := hero._hands[1].global_transform*Vector3(0,-.076,0)
	expect((art._bucket.global_position+Vector3.UP*.357).distance_to(grip)<.001,"bucket attached to hand")
	water.act(s,"pail:pour:1")
	expect(Water.stage(s)==Water.CARRY and s.story==quest and s.bag==bag,"cannot pour at well")
	var carried := restored(s)
	expect(carried!=null and Water.stage(carried)==Water.CARRY and not carried.has_meta(Water.EVENT),"safe load carrying")
	if carried!=null:
		game.restore(carried)
		s = game.s
	game.move_to("room","home",0,1,Vector2(-4,-2))
	expect(Water.can_wash(s) and water.panel(s,"wash").rows[0].id=="pail:pour:1","clean bowl")
	tick("water:wash",1)
	expect(art._stand.visible and not art._bowl.visible and not art._line.visible,"empty bowl")
	water.act(s,"pail:pour:1")
	water.act(s,"pail:pour:1")
	tick("water:wash",46)
	expect(art._bucket.rotation.x>1.4 and art._bowl.visible and art._spray.get_surface_count()==1,"stream pours into bowl")
	for i: int in 2:
		var palm := hero._hands[i].global_transform*Vector3(0,-.076,0)
		var handle := art._bucket.global_transform*(Well.RIGHT_GRIP if i==0 else Well.LEFT_GRIP)
		expect(palm.distance_to(handle)<.023,"two-handed bucket contact "+str(palm.distance_to(handle)))
	tick("water:wash",61)
	expect(not art._bucket.visible and art._bowl.position.y>.70,"full bowl")
	var poured := restored(s)
	expect(poured!=null and Water.stage(poured)==Water.BASIN,"persistent bowl")
	s.hp=54
	s.stamina=10
	water.act(s,"pail:wash:2")
	water.act(s,"pail:wash:2")
	expect(s.hp==62 and s.stamina==26 and Water.stage(s)==Water.EMPTY,"one recovery")
	tick("water:wash",54)
	expect(art._rag.position.y>1.4 and not hero._weapon.visible,"cloth to face")
	tick("water:wash",54)
	expect(not art._bowl.visible and art._rag.position.y<.7,"empty after wash")
	tick("",1)
	expect(not art.visible and hero._weapon.visible,"return to play")
	game.move_to("field","",0,1,Vector2(3,2))
	tick("water:well",1)
	water.act(s,"pail:draw:3")
	tick("water:well",1,true)
	expect(art._bucket.position.y>.72 and art._spray.get_surface_count()==0,"still draw")
	game.move_to("room","home",0,1,Vector2(0,-3))
	tick("water:wash",1)
	water.act(s,"pail:pour:4")
	tick("water:wash",1,true)
	expect(art._bowl.visible and art._spray.get_surface_count()==0,"still pour")
	water.act(s,"pail:wash:5")
	tick("water:wash",1,true)
	expect(s.hp==62 and s.stamina==22 and not art._bowl.visible,"one benefit per day")
	expect(s.story.get("water",false) and s.bag==bag,"quest and inventory untouched")
	var prior: Dictionary = s.flags[Water.LEDGER].duplicate()
	for action: String in ["pail:draw:0","pail:draw:6","pail:pour:06","pail:wash:6:7","pail:jump:5"]:
		water.act(s,action)
		expect(s.flags[Water.LEDGER]==prior,"stale and malformed actions")
	game.advance(1440)
	game.move_to("field","",0,1,Vector2(3,2))
	water.act(s,"pail:draw:6")
	game.move_to("room","home",0,1,Vector2(0,-3))
	water.act(s,"pail:pour:7")
	s.hp = s.max_hp-3
	s.stamina = s.max_stamina-8
	water.act(s,"pail:wash:8")
	expect(s.hp==s.max_hp and s.stamina==s.max_stamina,"new day resets benefit without overflowing health or stamina")
	s.flags[Water.LEDGER] = {"step":777,"day":"a"}
	expect(Water.stage(s)==Water.EMPTY,"safe fallback")
	game.begin(2,317,0)
	tick("",1)
	expect(not art.visible and Water.stage(game.s)==Water.EMPTY and not game.s.flags.has(Water.LEDGER),"other slot remains separate")
	hero.queue_free()
	art.queue_free()
	await process_frame
	print("Waterworks ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
