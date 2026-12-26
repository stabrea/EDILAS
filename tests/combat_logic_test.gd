extends SceneTree
## Exercise contact, visual tells and action costs in disposable in-memory states.
const State = preload("res://core/state.gd")
const Combat = preload("res://combat/combat.gd")
const Encounters = preload("res://combat/encounters.gd")
const Lessons = preload("res://mark/attunement.gd")
const Swimming = preload("res://journey/swimming.gd")
const Session = preload("res://core/session.gd")
const Arena = preload("res://arena/arena.gd")
const Patterns = preload("res://arena/patterns.gd")
const DT := 1.0/60.
var combat := Combat.new()
var arena := Arena.new()
var empty: Array[Vector2i] = []
var checks := 0
var failures := 0

func check(ok:bool, message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL combat logic ",message)

func fixture()->State:
	var s:=State.new()
	s.mode="dungeon"
	s.place="dungeon0"
	combat.start(s)
	return s

func _shore()->void:
	var run:=Session.new()
	run.begin(1,1927,1)
	var s:=run.s
	s.pos=Vector2(4,5.47)
	check(not Swimming.active(s),"started on real millpond bank")
	var start:=s.stamina
	run.step(DT,{"move":Vector2.DOWN,"heavy":true})
	check(Swimming.active(s) and s.stamina<start,"began heavy on dry land and waded in")
	check(s.battle.windup==0. and s.battle.swing==0.,"wading ends the windup immediately")
	for frame in 21:run.step(DT,{})
	check(not s.battle.fx.any(func(f:Dictionary)->bool:return f.style=="arc"),"no land strike while swimming")
	s.pos=Vector2(4,5.47)
	run.step(DT,{"move":Vector2.DOWN,"guard":true})
	check(Swimming.active(s) and not s.battle.guard and s.battle.parry==0.,"no swimming guard")

func _field()->void:
	var s:=fixture()
	var healer:=Encounters.create(s,"source",Vector2.ZERO,1,"Mycelium Network")
	var ally:=Encounters.create(s,"ally",Vector2(2,0),1,"Rot Wolf")
	ally.hp=10.0
	s.battle.mobs=[healer,ally]
	s.block_fn=func(q:Vector2i)->bool:return q==Vector2i.RIGHT
	Encounters._resolve(s,healer)
	check(ally.hp==10.,"healing pulse stopped by stone wall")
	s.block_fn=Callable()
	Encounters._resolve(s,healer)
	check(ally.hp>10.,"visible ally receives healing")
	var drain:=Encounters.create(s,"wraith",Vector2.RIGHT,3,"Drowned One")
	drain.target=s.pos
	drain.radius=1.
	drain.hp=5.
	s.hp=1.
	s.battle.immune=0.
	Encounters._resolve(s,drain)
	check(s.hp==0.0 and is_equal_approx(drain.hp,5.5),"drain limited to actual HP lost")
	var tired:=fixture()
	var wolf:=Encounters.create(tired,"wolf",Vector2(3,0),0,"Wild Wolf")
	wolf.line=true
	wolf.radius=.56
	wolf.target=Vector2.ZERO
	wolf.root=.4
	Encounters._resolve(tired,wolf)
	check(tired.hp==100. and wolf.p==Vector2(3,0),"pinned wolf cannot bite from three tiles away")
	wolf.root=0.
	wolf.cd=0.
	Encounters._think(tired,wolf,DT,true,1.)
	check(wolf.line and wolf.tell>0.,"unbound wolf telegraphs a new charge")
	for n in 48:Encounters._think(tired,wolf,DT,true,1.)
	check(tired.hp<100. and wolf.p.distance_to(tired.pos)<.08,"unbound wolf reaches target")
	var dart:=Encounters.create(tired,"ranged",Vector2.RIGHT,0,"Spore Sprite")
	dart.target=tired.pos
	dart.radius=.8
	dart.root=.4
	tired.battle.immune=0.
	var before:=tired.hp
	Encounters._resolve(tired,dart)
	check(tired.hp<before,"pin does not cancel a locked ranged shot")
	var idle:=fixture()
	var dead:=Encounters.create(idle,"dead",Vector2.RIGHT,0,"Green Slime")
	dead.hp=0.
	dead.active=true
	var distant:=Encounters.create(idle,"distant",Vector2(8,0),0,"Green Slime")
	idle.battle.mobs=[dead,distant]
	Encounters.tick(idle,DT)
	check(idle.battle.mobs==[distant] and not idle.battle.aggro,"a defeated attacker cannot hold aggro")
	Encounters.tick(idle,DT)
	check(idle.battle.kills==1,"one kill across successive ticks")

func _magic()->void:
	var run:=Session.new()
	run.begin(1,1927,1)
	var pilgrim:=run.s
	pilgrim.companion="marcus"
	pilgrim.social.bonds.elena=1000
	pilgrim.social.bonds.marcus=1000
	pilgrim.flags.party_support={"lead":"marcus","mate":"elena","ready":0.,"rev":1}
	check(not pilgrim.near("elena"),"Elena is away from her post")
	Lessons.choose(pilgrim,"lesson:learn:healer")
	check(Lessons.equipped(pilgrim)=="healer","a second companion can still teach")
	var s:=fixture()
	s.mark.field_art={"focus":"healer","casts":{"healer":0,"warden":0,"vector":0,"echo":0},"tithe":0}
	check(not Lessons.status(s).contains("Ready"),"healer at full HP")
	s.hp-=20.
	check(Lessons.status(s).contains("Ready"),"injured hero")
	s.battle.shield=1
	s.mark.field_art.focus="warden"
	check(not Lessons.status(s).contains("Ready"),"existing shield")
	s.mark.field_art.focus="vector"
	var foe:=Encounters.create(s,"retreat",Vector2.RIGHT,0,"Wild Wolf")
	foe.fleeing=true
	s.battle.mobs=[foe]
	check(not Lessons.status(s).contains("Ready"),"no eligible target")
	foe.fleeing=false
	check(Lessons.status(s).contains("Ready"),"vector has a target")
	s.mark.field_art.focus="echo"
	check(not Lessons.status(s).contains("Ready"),"unpaid echo")
	s.battle.kills=1
	check(Lessons.status(s).contains("Ready"),"earned echo")
	s.mode="room"
	check(not Lessons.status(s).contains("Ready"),"inside house")
	s.mark.field_art.focus=""
	s.mode="field"
	s.place=""
	s.pos=Vector2(12,0)
	s.mark.imprint="slam"
	foe.p=Vector2(11.6,0)
	foe.fleeing=true
	var active:=Encounters.create(s,"attacker",Vector2(13,0),0,"Wild Wolf")
	s.battle.mobs.append(active)
	combat._imprint(s,Vector2.RIGHT)
	check(foe.hp==foe.max_hp and not foe.active,"a retreating wolf escapes the slam")
	check(active.hp<active.max_hp,"a valid target still takes damage")

func _arena()->void:
	var s:=fixture()
	s.mode="arena"
	arena.enter(s,"slime")
	var a:=s.arena
	for move:String in Patterns.MOVES:
		if Patterns.MOVES[move][1] not in ["leap","warp","erupt"]:continue
		for x:float in [20.,312.,776.]:
			a.x=x
			a.move=move
			Patterns.aim(a)
			var zone:Rect2=a.zones[0]
			check(is_equal_approx(zone.get_center().x,a.target),"warning matches "+move+" landing at "+str(x))
	for from:float in [280.,460.]:
		for move:String in ["snare","cut"]:
			arena.enter(s,"slime")
			a=s.arena
			a.x=370.
			a.bx=from
			a.facing=-signf(from-a.x)
			a.move=move
			arena._incoming(s)
			check((a.vx*(from-a.x)>0.)==(move=="snare"),"contact direction on "+move)
	arena.enter(s,"slime")
	a=s.arena
	a.state="rest"
	a.life=1.
	a.ward=false
	a.bx=a.x+32.
	s.mark.imprint="slam"
	s.stamina=100.
	arena.tick(s,DT,{"imprint":true,"attack":true})
	check(a.state=="death" and a.life==0.,"slam finishes boss")
	check(a.attack_count==0 and s.stamina==100.,"lethal slam suppresses queued strike")

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	_shore()
	_field()
	_magic()
	_arena()
	print("Combat logic ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
