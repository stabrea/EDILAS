extends SceneTree
## All agents in memory. Write only a unique QA namespace in the test runner.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Stable = preload("res://community/stable.gd")
const Paddock = preload("res://pilgrimage3d/stable.gd")
const Space = preload("res://combat/space.gd")
const Hero = preload("res://pilgrimage3d/hero.gd")
const Appearance = preload("res://actors/appearance.gd")
const State = preload("res://core/state.gd")
var game := Session.new()
var care := Stable.new()
var tests := 0
var fails := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, msg: String) -> void:
	tests += 1
	if not ok:
		fails+=1
		if fails<14: printerr("FAIL stable ",msg)

func action(verb: String) -> String:
	for row: Dictionary in care.panel(game.s,"yard").rows:
		if row.id.ends_with(":"+verb): return row.id
	return ""

func choose(verb: String) -> String:
	var token := action(verb)
	check(not token.is_empty(),"missing "+verb)
	return care.act(game.s,token)

func run() -> void:
	game.begin(1,1927,1)
	var s := game.s
	check(not Stable.near_yard(s) and action("adopt")=="" and not s.flags.has(Stable.KEY),"wild from a distance")
	check(Stable.pace(s)==1.0,"unmounted")
	s.pos=Vector2(0,4)
	check(Stable.near_yard(s),"fire path within range")
	var destinations := game.candidates().filter(func(entry: Dictionary)->bool: return entry.kind=="stable")
	check(destinations.size()==1,"paddock target present")
	if not destinations.is_empty(): check(game.interact(destinations[0])=="go:stable:yard","open yard")
	var wallet := s.gold
	var old := action("adopt")
	choose("adopt")
	var h := Stable.herd(s)
	check(h.count==1 and h.out and not h.ride and s.gold==wallet,"free adoption")
	care.act(s,old)
	check(h.count==1 and action("pair")=="" and action("ride")=="","no stale adoption or impatient ride")
	var berry := s.count("berry")
	old=action("feed")
	choose("feed")
	care.act(s,old)
	check(h.trust[0]==1 and s.count("berry")==berry-1 and action("feed")=="","one berry only")
	choose("groom")
	check(h.trust[0]==2 and action("groom")=="","groom once")
	check(choose("ride")=="close" and Stable.pace(s)==1.35,"first ride")
	var initial := s.pos
	for i in 6:
		game.step(1.0/60.0,{"move":Vector2.DOWN})
	check(absf(s.pos.y-initial.y-4.10*1.35*0.1)<0.001,"actual boosted movement")
	s.pos=initial
	s.companion="marcus"
	check(Stable.pace(s)==1.35 and s.companion=="marcus","companion independent")
	s.battle.aggro=true
	check(Stable.pace(s)==1.0,"flee battle")
	s.battle.aggro=false
	s.pos=Vector2(4,6)
	check(Stable.pace(s)==1.0 and h.ride,"water")
	s.pos=Vector2(0,4)
	s.mode="room"
	check(Stable.pace(s)==1.0,"indoors")
	s.mode="field"
	check(Stable.pace(s)==1.35,"back on land")
	s.gold=0
	choose("pair")
	check(h.count==1 and s.gold==0,"no second stall on credit")
	s.gold=wallet
	old=action("pair")
	choose("pair")
	care.act(s,old)
	check(h.count==2 and h.chosen==1 and s.gold==wallet-20 and not h.out and not h.ride,"one new adult")
	check(action("breed")=="","feed before nesting")
	choose("groom")
	choose("feed")
	var herbs := s.count("herb")
	old=action("breed")
	choose("breed")
	care.act(s,old)
	check(h.due==s.day+1 and s.count("herb")==herbs-2,"one nest")
	Stable.day(s)
	check(h.count==2,"not early")
	game.advance(1440)
	Stable.day(s)
	Stable.day(s)
	check(h.count==3 and h.due==0 and action("breed")=="","one calf")
	choose("2")
	check(not Stable.adult(h,2) and action("ride")=="","calf too small")
	var keep := s.count("carrot")
	check(s.trade({},{"carrot":5}),"more feed")
	choose("feed")
	choose("groom")
	for i in 5:
		game.advance(1440)
		Stable.day(s)
	check(h.growth==1,"no growth while unfed")
	check(s.count("carrot")<=keep,"perishable feed expired during the five-day gap")
	check(s.trade({},{"carrot":2}),"fresh feed for two more nights")
	for i in 2:
		choose("feed")
		game.advance(1440)
		Stable.day(s)
		Stable.day(s)
	check(h.growth==3 and Stable.adult(h,2),"three fed nights")
	choose("ride")
	check(Stable.pace(s)==1.35 and h.chosen==2,"calf reaches adulthood")
	choose("walk")
	check(h.out and not h.ride,"walk")
	choose("home")
	check(not h.out and not h.ride,"send home")
	choose("follow")
	choose("0")
	choose("ride")
	s.companion=""
	if OS.get_user_data_dir().contains("EDILAS_QA_"):
		var vault := Archive.new("herd_%s_%s"%[OS.get_process_id(),Time.get_ticks_usec()],true)
		check(vault.write(s),"write "+vault.error)
		var loaded := vault.read_slot(1)
		check(loaded!=null and Stable.herd(loaded)==h,"restore "+vault.error)
		if loaded:
			game.restore(loaded)
			check(Stable.pace(loaded)==1.35,"ride after reload")
			choose("home")
			check(not Stable.herd(loaded).out and h.out,"independent instances")
			game.restore(s)
	var invalid := State.new()
	invalid.flags[Stable.KEY]={"count":88,"chosen":"bad"}
	check(Stable.herd(invalid).is_empty() and Stable.pace(invalid)==1.0,"invalid legacy data")
	game.begin(2,1,0)
	check(Stable.herd(game.s).is_empty() and Stable.herd(s).count==3,"separate slots")
	_check_render(s)
	print("Paddock ",tests," checks, ",fails," failures")
	quit(1 if fails else 0)

func _check_render(s: State) -> void:
	var paddock := Paddock.new()
	var hero := Hero.new()
	root.add_child(paddock)
	root.add_child(hero)
	hero.configure(Appearance.preset(0),false)
	hero.position=Vector3(s.pos.x,0.0,s.pos.y)
	var h:=Stable.herd(s)
	for i in 90:
		var t := i/60.0
		s.elapsed=t
		s.battle.moving=true
		hero.pose(t,1.0,"walk",0.0)
		paddock.sync(s,1.0/60.0,false,hero)
		var animal := paddock._herd[0]
		check(animal._saddle.visible and not hero._weapon.visible,"travel gear")
		check((paddock._reins[0].global_transform*Vector3.BACK).distance_to(animal._face.global_transform*Vector3(-0.141,-0.08,0.182))<0.001,"rein follows antlers")
		check(animal.position==hero.position and absf(hero._root.position.y-animal.seat.y-0.088)<0.001,"saddle lock")
		check(hero._feet[0].global_position.distance_to(hero._feet[1].global_position)>0.56,"feet clear back")
		check(animal._upper[0].rotation.x!=animal._upper[1].rotation.x or i==0,"alternating gait")
	var triangles := 0
	for part: MeshInstance3D in paddock._herd[0].find_children("*","MeshInstance3D",true,false):
		if part is MeshInstance3D and part.mesh is ArrayMesh:
			triangles += part.mesh.surface_get_array_index_len(0)/3
	check(triangles<4600,"triangle budget "+str(triangles))
	print("Valehart ",triangles," triangles")
	h.ride=false
	h.growth=0
	hero.pose(1.0,0.0,"idle",0.0)
	paddock.sync(s,0.1,false,hero)
	check(hero._weapon.visible and not paddock._herd[0]._saddle.visible,"dismount restores weapon")
	check(paddock._herd[2].scale.x<0.55,"calf")
	var u:=paddock._herd[0]._ears.global_transform
	for i in 60:
		s.elapsed+=0.05
		paddock.sync(s,0.05,false,hero)
	check(not u.is_equal_approx(paddock._herd[0]._ears.global_transform),"moving ears")
	paddock.sync(s,0.1,true,hero)
	var hold:=paddock._herd[0]._tail.global_transform
	for i in 20:
		s.elapsed+=0.05
		paddock.sync(s,0.05,true,hero)
	check(hold.is_equal_approx(paddock._herd[0]._tail.global_transform),"reduced motion")
	for i in 70:
		s.pos.y-=0.06
		s.facing=Vector2.UP
		s.elapsed+=0.05
		paddock.sync(s,0.05,false,hero)
		check(Space.fits(s,paddock._trail),"trail avoids solid tiles")
	check(paddock._trail.distance_to(s.pos)<2.6,"kept up outdoors")
	s.set_meta(&"valehart_care",[s.elapsed,"feed",733,"berry"])
	paddock.sync(s,0.0,false,hero,0.1)
	check(paddock._food.visible,"feed while paused")
	for i in 8: paddock.sync(s,0.0,false,hero,0.1)
	check(not paddock._food.visible and paddock._heart.visible,"reaction reaches muzzle")
	for i in 8: paddock.sync(s,0.0,false,hero,0.1)
	check(not paddock._heart.visible,"reaction clears")
	s.mode="room"
	paddock.sync(s,0.05,false,hero)
	check(not paddock.visible,"stabled indoors")
	paddock.free()
	hero.free()
