extends SceneTree
const State = preload("res://core/state.gd")
const Combat = preload("res://combat/combat.gd")
const Party = preload("res://community/party.gd")
const Monsters = preload("res://combat/encounters.gd")
const Intent = preload("res://community/party_intent.gd")
var combat:=Combat.new()
var party:=Party.new()
var checks:=0
var failures:=0
var walls: Dictionary={}

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL companion ",label)

func blocked(p: Vector2i) -> bool:
	return walls.has(p)

func fixture(id: String) -> State:
	var state:=State.new()
	state.mode="dungeon"
	state.block_fn=blocked
	state.companion="lily" if id=="marcus" else "marcus"
	state.social={"bonds":{id:1000,state.companion:1000},"injury":{}}
	state.flags[Party.KEY]={"mate":id,"lead":state.companion,"rev":1,"ready":0.0}
	combat.start(state)
	state.battle.aggro=true
	state.battle.assist=0.0
	return state

func foe(s: State,id: String,p: Vector2) -> Dictionary:
	var enemy:=Monsters.create(s,id,p,0,"Wild Wolf")
	enemy.active=true
	s.battle.mobs.append(enemy)
	return enemy

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	quit(1)
	var s:=fixture("marcus")
	var miss:=foe(s,"miss",Vector2(0.6,0))
	miss.tell=0.05
	miss.radius=0.2
	var charge:=foe(s,"charge",Vector2(2,0))
	charge.tell=0.3
	charge.target=Vector2(-1,0)
	charge.line=true
	charge.radius=0.4
	var blast:=foe(s,"blast",Vector2(0,2.2))
	blast.tell=0.15
	blast.zones=[[s.pos,0.6]]
	party.tick(s,0.02)
	check(blast.stun>0.0 and charge.stun==0.0 and miss.stun==0.0,"soonest real hit, including secondary blast")
	party.tick(s,0.02)
	check(charge.stun==0.0 and s.battle.fx.size()==2 and s.messages.is_empty(),"one quiet assist")
	s.elapsed=8.0
	party.tick(s,0.02)
	check(charge.stun>0.0 and miss.stun==0.0,"line crossing beats nearer miss")
	s.elapsed=16.0
	party.tick(s,0.02)
	check(miss.tell>0 and miss.stun==0.0 and s.flags[Party.KEY].ready==16.0,"keep the next interrupt for an actual threat")
	miss.target=s.pos
	party.tick(s,0.02)
	check(miss.stun>0.0 and s.flags[Party.KEY].ready==24.0,"new threat interrupted without wasting cooldown")
	s=fixture("garrett")
	var wolf:=foe(s,"wolf",Vector2(2.5,0))
	var usual:=Intent.post(s,"marcus",Vector2.ZERO,false)
	check(usual.x>0.0 and usual.y<0.0,"preferred shoulder")
	wolf.tell=0.47
	wolf.line=true
	wolf.target=Vector2.LEFT
	wolf.radius=0.65
	for mate: bool in [false,true]:
		var alternative:=Intent.post(s,"marcus",Vector2.ZERO,mate)
		check(alternative.is_finite() and absf(alternative.y)>wolf.radius,"leave the charge lane even during a cached plan")
		check(alternative.length()<1.5 and not Intent._incoming(wolf,alternative),"nearby safe stance")
		if not mate:s.battle.companion=alternative
		else:check(alternative.distance_to(s.battle.companion)>0.7,"distinct flanks")
	wolf.line=false
	wolf.target=Vector2(0,2)
	wolf.zones=[[usual,0.42]]
	s.elapsed=1.0
	var evade:=Intent.post(s,"marcus",Vector2.ZERO,false)
	check(evade.is_finite() and not Intent._incoming(wolf,evade),"step out of secondary splash")
	wolf.tell=0.0
	s.elapsed=2.0
	check(Intent.post(s,"marcus",Vector2.ZERO,false).is_equal_approx(usual),"rejoin preferred shoulder")
	walls={Vector2i(1,0):true}
	s.elapsed=3.0
	check(Intent.post(s,"marcus",Vector2.ZERO,false)==Vector2.INF,"wall blocks hidden wolf")
	walls.clear()
	s=fixture("garrett")
	var rear:=foe(s,"behind",Vector2(-0.4,0))
	var ahead:=foe(s,"ahead",Vector2(2.5,0))
	party.tick(s,0.02)
	check(ahead.expose==2.0 and rear.expose==0.0,"flank player target")
	s=fixture("eldric")
	var still:=foe(s,"still",Vector2(0.5,0))
	var pursuer:=foe(s,"pursuer",Vector2(2.5,0))
	pursuer.moving=true
	pursuer.dir=Vector2.LEFT
	party.tick(s,0.02)
	check(pursuer.chill==2.0 and still.chill==0.0,"slow moving pursuer")
	s=fixture("elena")
	var idle:=foe(s,"idle",Vector2(0.45,0))
	idle.active=false
	var fleeing:=foe(s,"flee",Vector2(0.6,0))
	fleeing.fleeing=true
	var live:=foe(s,"live",Vector2(2.5,0))
	combat._friend(s,0.02)
	check(live.hp==live.max_hp-4.65 and idle.hp==idle.max_hp and fleeing.hp==fleeing.max_hp,"escort ignores idle and fleeing")
	check(s.battle.companion.x>0.0 and s.battle.assist==2.2,"guard approaches at normal cadence")
	combat._friend(s,0.02)
	check(s.battle.fx.size()==1,"no extra strike")
	s.battle.assist=0.0
	walls[Vector2i(1,0)]=true
	combat._friend(s,0.02)
	check(s.battle.fx.size()==1,"wall prevents strike")
	walls.clear()
	s.hp=30.0
	s.battle.hurt=0.15
	party.tick(s,0.02)
	for i in 25:
		s.elapsed+=0.02
		party.tick(s,0.02)
	var pos: Vector2=s.get_meta(Party.MOTION).p
	check(pos.x<0.0 and pos.length()<0.9 and s.hp==36.0,"doctor closes behind wounded player")
	check(s.flags[Party.KEY].size()==4 and s.messages.is_empty(),"transient formation and quiet treatment")
	s=fixture("lily")
	var closing:=foe(s,"closing",Vector2(2,0))
	var weak:=foe(s,"weak",Vector2(1,0))
	weak.hp=3.0
	closing.tell=0.2
	closing.target=s.pos
	closing.radius=0.8
	s.hp=20.0
	s.companion="garrett"
	check(Intent.strike_target(s).id=="closing","rescue takes priority")
	closing.tell=0.0
	check(Intent.strike_target(s).id=="weak","finish a reachable threat in crisis")
	s.mode="arena"
	check(Intent.strike_target(s).is_empty(),"solo duel")
	s.mode="field"
	check(Intent.strike_target(s).is_empty(),"Haven sanctuary")
	print("Companion intent ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
