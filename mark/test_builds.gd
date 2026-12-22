extends SceneTree
## Seeded equipment and training comparisons, not a fresh-start route.
## Drives Session, the shared combat formula, recipe pricing and arena ticks.
const Session = preload("res://core/session.gd")
const Catalog = preload("res://combat/catalog.gd")
const Build = preload("res://craft/building.gd")
const Kitchen = preload("res://craft/workshop.gd")
const STEP := 1.0 / 60.0
const LOADOUTS := [
	["warrior","str","sword",0.27,4],
	["shadow","agi","bow",0.15,4],
	["architect","int","staff",0.15,3]
]
var fails:=0

func _check(ok: bool, label: String) -> void:
	if not ok:
		fails+=1
		push_error(label)

func _initialize() -> void:
	for build: Array in LOADOUTS:
		for difficulty: int in 3:
			_fight(build,difficulty)
	_temper()
	print("Build failures ",fails)
	quit(0 if fails==0 else 1)

func _fight(build: Array, difficulty: int) -> void:
	var run:=Session.new()
	run.begin(2, 1927, difficulty)
	var s:=run.s
	_check(s.level==1 and s.xp==0,"no startup XP")
	s.award("social",150)
	_check(s.level==5 and s.mark.points==15,"level 5 grant")
	var weapon: String=build[2]
	if s.count(weapon)==0:
		_check(s.trade({},{weapon:1}),"obtain "+weapon)
	run.combat.act(s,"equip:"+weapon)
	run.mark.act(s,"job:"+build[0])
	for i: int in 5:
		run.mark.act(s,"focus:"+build[1])
	_check(is_equal_approx(s.mod("power"),build[3]),"field power "+weapon)
	_check(Build.cost(s,"workbench").wood==build[4],"build price "+weapon)
	var base:=Catalog.damage(s)
	_check(s.trade({},{"ale":1}),"ale")
	_check(Kitchen.eat(s,"ale",false),"drink ale")
	var ready:=Catalog.damage(s)
	_check(is_equal_approx(ready-base,3.0*(1.0+float(build[3]))),"food before mastery")
	run.fight("harvest",true)
	var frame:=0
	while frame<60*90 and s.mode=="arena":
		var a:=s.arena
		var distance: float=a.bx-a.x
		var intent:=Vector2(signf(distance),0) if absf(distance)>35.0 else Vector2.ZERO
		var dodge: bool=a.state=="tell" and a.until<=0.078
		run.step(STEP,{"attack":true, "move":intent, "dodge":dodge})
		frame+=1
	_check(s.mode=="field" and s.claimed.has("duel:harvest:1"),"rematch win "+weapon)
	print("L5 ",weapon," difficulty=",difficulty," base=",snappedf(base,0.01)," with_ale=",snappedf(ready,0.01)," seconds=",snappedf(frame*STEP,0.01)," HP_after_return=",s.hp)

func _temper() -> void:
	var run:=Session.new()
	run.begin(3,1927,1)
	var s:=run.s
	run.mark.won(s,"harvest")
	s.award("combat",2000)
	var previous:=s.mod("imprint")
	s.battle.imprint_cd=8.0
	run.mark.act(s,"temper:vine:0")
	_check(s.mark.tempered.is_empty(),"no free upgrade")
	_check(s.trade({},{"essence":7}),"obtain essence")
	run.mark.act(s,"temper:vine:0")
	run.mark.act(s,"temper:vine:0")
	_check(s.count("essence")==5 and s.mark.tempered.vine==1,"stale action blocked")
	run.mark.act(s,"temper:vine:1")
	_check(s.count("essence")==1 and s.mark.tempered.vine==2,"second rank")
	_check(is_equal_approx(s.mod("imprint"),previous+0.1) and s.battle.imprint_cd==8.0,"preserves current timer")
	run.mark.won(s,"blight")
	run.mark.act(s,"equip:spore")
	_check(is_equal_approx(s.mod("imprint"),previous),"new gift has its own ranks")
