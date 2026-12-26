extends SceneTree
## Exercise followers in disposable records. Collision fixtures use the real sweep.
const Party = preload("res://community/party.gd")
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Monsters = preload("res://combat/encounters.gd")
const Space = preload("res://combat/space.gd")
const Field = preload("res://view/field.gd")
const Ensemble = preload("res://pilgrimage3d/ensemble.gd")
var game:=Session.new()
var party:=game.party
var checks:=0
var failures:=0
var walls: Dictionary={}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		if failures<15: printerr("FAIL party ",label)

func start(lead: String="marcus") -> void:
	game.begin(1,1927,1)
	game.s.social.bonds[lead]=1000
	game.s.pos=Vector2(game.world.lookup(lead).p)+Vector2.DOWN
	game.social.act(game.s,"ally:"+lead)
	check(game.s.companion==lead,"ordinary first recruitment")
	game.s.pos=Vector2.ZERO
	game.s.battle.companion=Vector2.ZERO

func option(prefix: String) -> String:
	for row: Dictionary in party.panel(game.s,"friends").rows:
		if row.id.begins_with(prefix+":"): return row.id
	return ""

func recruit(id: String) -> String:
	game.s.social.bonds[id]=1000
	var key:=option("join:"+id)
	check(key!="" and party.act(game.s,key)=="page:friends","recruited "+id)
	check(Party.second_id(game.s)==id and id!=game.s.companion,"distinct partner")
	check(party.act(game.s,key)=="","double tap rejected")
	return key

func blocked(p: Vector2i) -> bool:
	return walls.has(p)

func clock(dt: float) -> void:
	game.s.elapsed+=dt
	party.tick(game.s,dt)

func run() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	quit(1)
	start()
	var s:=game.s
	var db:=Archive.new("party_"+str(Time.get_ticks_usec()),true)
	check(db.write(s),"save existing single escort")
	check(not s.flags.has(Party.KEY) and Party.second_id(s)=="","old state read only")
	s.social.bonds.lily=999
	check(option("join:lily")=="" and option("join:marcus")=="","ten hearts and distinct")
	s.social.bonds.lily=1000
	var request:=option("join:lily")
	s.social.injury.lily=s.day+1
	check(party.act(s,request)=="" and option("join:lily")=="","no wounded recruits")
	s.social.injury.lily=s.day
	s.social.bonds.marcus=999
	check(party.act(s,request)=="","lead needs ten hearts too")
	s.social.bonds.marcus=1000
	s.pos=Vector2(-21,-2)
	check(party.act(s,request)=="","return to Haven")
	s.pos=Vector2.ZERO
	var invite:=recruit("lily")
	check(db.write(s),"party saved "+db.error)
	game.restore(db.read_slot(1))
	s=game.s
	check(Party.second_id(s)=="lily" and not s.has_meta(Party.MOTION),"saved member, fresh path")
	clock(0.017)
	var cast:=Ensemble.new()
	root.add_child(cast)
	Party.draw(s,cast._person)
	check(cast._bodies.has("support") and cast._bodies.support.id=="lily","visible ally")
	var field:=Field.new()
	field._world=game.world
	cast.sync(field,s,0.016,false,{})
	check(cast._bodies.has("escort") and cast._bodies.has("support"),"two visible followers")
	check(not cast._bodies.has("marcus") and not cast._bodies.has("lily"),"no second copy at work")
	s.social.married=true
	s.social.partner="lily"
	game.move_to("room","home",0)
	clock(0.02)
	cast.sync(field,s,0.016,false,{})
	check(cast._bodies.has("support") and not cast._bodies.has("kin_partner"),"one spouse in farmhouse")
	cast.free()
	field.free()
	var dismiss:=option("send:lily")
	check(party.act(s,dismiss)=="page:friends" and Party.second_id(s)=="" and s.companion=="marcus","send second home")
	check(party.act(s,invite)=="" and party.act(s,dismiss)=="","stale menus")
	recruit("lily")
	s.flags.injured=true
	clock(0.016)
	check(not Party.second_id(s),"injured lead ends party")
	for id: String in Party.ROLES:
		start("lily" if id=="marcus" else "marcus")
		s=game.s
		recruit(id)
		s.block_fn=blocked
		s.mode="dungeon"
		s.place="dungeon0"
		s.battle.aggro=true
		s.battle.hurt=0.2
		s.hp=40.0
		s.stamina=45.0
		var foe := Monsters.create(s,"practice",Vector2(1,0),0,"Wild Wolf")
		s.battle.mobs=[foe]
		foe.tell=0.3
		foe.target=s.pos
		foe.radius=0.7
		var old:=var_to_bytes([s.bag,s.gold,s.xp,s.battle.kills,foe.hp])
		clock(1.2)
		check(s.battle.fx.is_empty(),"no inactive targets")
		foe.active=true
		var idle:=Monsters.create(s,"idle",s.get_meta(Party.MOTION).p,0,"Wild Wolf")
		s.battle.mobs.append(idle)
		s.mode="arena"
		clock(0.02)
		check(s.battle.fx.is_empty(),"solo arena")
		s.mode="dungeon"
		clock(0.02)
		match id:
			"marcus": check(foe.tell==0.0 and foe.stun>0.0,"interrupt")
			"lily": check(s.stamina==57.0,"stamina")
			"elena": check(s.hp==46.0,"healing")
			"eldric": check(foe.chill==2.0,"frost")
			"garrett": check(foe.expose==2.0,"weak point")
		check(s.battle.fx.size()==2 and old==var_to_bytes([s.bag,s.gold,s.xp,s.battle.kills,foe.hp]),"single support effect, no reward")
		var ready: float=s.flags[Party.KEY].ready
		clock(1.0)
		check(s.flags[Party.KEY].ready==ready and s.battle.fx.size()==2,"support cooldown")
		party.death(s)
		game.social.death(s)
		check(s.social.injury[id]==s.day+1 and s.companion=="" and Party.second_id(s)=="","rest after defeat")
	start()
	recruit("lily")
	s=game.s
	s.block_fn=blocked
	s.pos=Vector2(4,0)
	s.battle.companion=s.pos
	walls={Vector2i(1,0):true,Vector2i(1,-1):true,Vector2i(1,1):true}
	s.get_meta(Party.MOTION).p=Vector2.ZERO
	var prior:=Vector2.ZERO
	for i in 145:
		clock(1.0/60.0)
		var p: Vector2=s.get_meta(Party.MOTION).p
		check(Space.fits(s,p) and prior.distance_to(p)<=0.08,"walk around wall")
		prior=p
	check(prior.distance_to(s.pos)<1.8,"rejoin around a corner")
	walls[Vector2i(4,0)]=true
	clock(0.05)
	check(s.get_meta(Party.MOTION).swam and s.get_meta(Party.MOTION).p==prior,"wait at bank")
	walls.clear()
	s.pos=Vector2(8,1)
	clock(0.05)
	check(not s.get_meta(Party.MOTION).get("swam",false) and s.pos.distance_to(s.get_meta(Party.MOTION).p)<2.0,"land on dry ground")
	var watch:=Monsters.create(s,"waiting",Vector2(10,1),0,"Wild Wolf")
	watch.active=true
	s.battle.aggro=true
	s.battle.mobs=[watch]
	s.stamina=35.0
	walls={Vector2i(9,0):true,Vector2i(9,1):true,Vector2i(9,2):true}
	clock(0.025)
	check(s.stamina==35.0,"blocked sight line prevents support")
	walls.clear()
	watch.fleeing=true
	clock(0.025)
	check(s.stamina==35.0,"no support against fleeing enemy")
	watch.fleeing=false
	clock(0.025)
	check(s.stamina==47.0,"clear line to threat")
	var when: float=s.flags[Party.KEY].ready
	party.act(s,option("send:lily"))
	s.pos=Vector2.ZERO
	recruit("lily")
	check(s.flags[Party.KEY].ready==when,"rejoining does not refresh cooldown")
	s.flags[Party.KEY]={"lead":"marcus","mate":"lily","ready":"corrupt"}
	check(Party.second_id(s)=="","ignore invalid record")
	start()
	check(Party.second_id(game.s)=="" and not game.s.has_meta(Party.MOTION),"new session clean")
	check(game.modules.get("party")==party,"active party module")
	recruit("lily")
	s=game.s
	s.pos=Vector2(game.world.lookup("lily").p)
	check(not game.near("lily") and not game.candidates().any(func(a:Dictionary)->bool:return a.id=="lily"),"duplicate native anchor suppressed")
	game.move_to("room","home",0)
	game.step(1.0/60.0,{})
	check(s.get_meta(Party.MOTION).zone==Party._zone(s),"new room follow")
	game.fight("marcus",true)
	check(option("send:lily")=="" and Party.second_id(s)=="lily","duel suspends party")
	game._resolve_match("lost")
	check(Party.second_id(s)=="lily" and not s.social.injury.has("lily"),"solo defeat spares the party")
	game.social.act(s,"dismiss")
	check(Party.second_id(s)=="" and s.flags[Party.KEY].mate=="","dismissing lead ends trip")
	start()
	recruit("lily")
	game.fall()
	check(game.s.social.injury.lily==game.s.day+1 and game.s.social.injury.marcus==game.s.day+1 and not Party.second_id(game.s),"field defeat rests both")
	game.rest()
	check(Party._ready_friend(game.s,"lily"),"recovered after rest")
	start()
	recruit("lily")
	game.s.flags[Party.KEY].ready=game.s.elapsed+6.0
	var slots:=Archive.new("escorts_"+str(Time.get_ticks_usec()),true)
	check(slots.write(game.s),"write cooldown")
	game.restore(slots.read_slot(1))
	check(game.s.flags[Party.KEY].ready==game.s.elapsed+6.0,"cooldown retained")
	game.move_to("dungeon","dungeon0",0,1)
	for i in 48:
		game.step(1.0/60.0,{"move":Vector2.RIGHT})
		var motion: Dictionary=game.s.get_meta(Party.MOTION,{})
		check(not motion.is_empty() and Space.fits(game.s,motion.p),"floor-one movement")
	check(Party.second_id(game.s)=="lily" and game.s.companion=="marcus","team crosses threshold")
	print("Party ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
