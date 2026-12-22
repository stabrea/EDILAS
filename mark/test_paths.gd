extends SceneTree
## Progression, inventory and cross-module comparison for all weapon styles.
const Session = preload("res://core/session.gd")
const State = preload("res://core/state.gd")
const Mark = preload("res://mark/mark.gd")
const Names = preload("res://mark/catalog.gd")
const Modes = preload("res://mark/stances.gd")
const Choice = preload("res://mark/branches.gd")
const Catalog = preload("res://combat/catalog.gd")
const DT := 1.0/60.0
var assertions:=0
var failures:=0
var wins:=0
var mark:=Mark.new()

func _initialize() -> void:
	_check(Names.WEAPONS.size()==18 and Names.STANCES.size()==18,"roster")
	_check(Choice.CHOICES.size()==7 and Choice.STARS.size()==14,"branches")
	_keystones()
	_glyphs()
	_effects()
	for id: String in Names.WEAPONS:
		if not Catalog.WEAPONS.has(id):
			_check(false,"equipment missing "+id)
			continue
		for variant: String in ["1","2"]:
			_duel(id,variant)
	print("MARK PATHS ", assertions, " checks. Rematches won ",wins," / 36. Failures ",failures)
	quit(1 if failures else 0)

func _check(ok: bool, label: String) -> void:
	assertions+=1
	if not ok:
		failures+=1
		push_error(label)

func _fresh() -> State:
	var s:=State.new()
	s.award_fn=mark.award
	s.mod_fn=mark.bonus
	mark.start(s)
	return s

func _path(id: String, choice: String) -> State:
	var s:=_fresh()
	s.award("exploration",8000)
	s.unlocked=6
	mark.act(s,"branch:"+id+":"+choice)
	_check(s.mark.branches.is_empty(),"missing prerequisite "+id)
	mark.act(s,"unlock:"+id+":0")
	mark.act(s,"unlock:"+id+":1")
	mark.act(s,"branch:"+id+":"+choice)
	mark.act(s,"branch:"+id+":"+choice)
	s.mark=bytes_to_var(var_to_bytes(s.mark))
	_check(s.mark.resolve==44 and Choice.active(s,id,choice),"branch cost and retention "+choice)
	var page:=mark.panel(s,"path:"+id)
	_check(page.rows.size()==3 and "active" in page.rows[Choice.CHOICES[id].find(choice)].label,"visible fork "+choice)
	s.mark.daily={}
	return s

func _keystones() -> void:
	for path: String in Choice.CHOICES:
		var a: String=Choice.CHOICES[path][0]
		var b: String=Choice.CHOICES[path][1]
		var s:=_path(path,a)
		mark.act(s,"branch:"+path+":"+b)
		_check(Choice.active(s,path,a) and s.mark.coins==500,"hearth required "+a)
		s.mode="room"
		s.place="tavern"
		mark.act(s,"branch:"+path+":"+b)
		_check(s.mark.coins==490 and Choice.active(s,path,b),"switch "+b)
		mark.act(s,"refund")
		_check(s.mark.coins==440 and s.mark.resolve==60 and s.mark.branches.is_empty(),"refund "+path)
	var s:=_path("hearth","supper")
	s.exposure=50.0
	s.award("cooking",5)
	s.award("social",5)
	s.award("social",5)
	_check(s.mark.coins==505 and s.exposure==0,"one guest per day")
	s=_path("hearth","watch")
	s.companion="lily"
	s.hp=20
	s.stamina=10
	s.award("combat",12)
	_check(s.stamina==20 and s.mod("guard")>0.19,"watch")
	s=_path("renewal","nettle")
	s.exposure=30
	s.stamina=50
	s.award("foraging",8)
	_check(s.exposure==22 and s.stamina==55,"nettle")
	s=_path("renewal","graft")
	s.award("farming",4)
	s.award("farming",4)
	_check(s.mark.held.get("herb",0)==1,"graft held")
	s=_path("forge","training")
	s.award("crafting",10)
	for i: int in 4:
		s.award("combat",10)
	_check(s.mark.training.sword==70,"three training bonuses")
	s=_path("forge","smelt")
	for i: int in 3:
		s.award("mining",10)
	mark.act(s,"refund")
	_check(s.mark.held.iron==1,"held survives refund")
	s.trade_fn=func(actor: State, _cost: Dictionary, gain: Dictionary, _gold: int)->bool:
		actor.bag.iron=int(actor.bag.get("iron",0))+int(gain.iron)
		return true
	mark.act(s,"collect:iron")
	mark.act(s,"collect:iron")
	_check(s.mark.held.is_empty() and s.count("iron")==1,"iron once")
	s=_path("current","tidepool")
	s.battle.imprint_cd=45.0
	s.award("fishing",10)
	_check(s.battle.imprint_cd==15.0,"tidepool")
	s=_path("current","shoal")
	s.stamina=10
	_check(s.mod("speed")>=0.25 and s.mod("stamina")==8,"shoal")
	s=_path("memory","apprentice")
	s.award("combat",10)
	s.weapon="bow"
	s.award("combat",10)
	s.award("combat",10)
	_check(s.mark.training.bow==35,"apprentice")
	s=_path("memory","legacy")
	s.mark.daily={"social":0,"crafting":2,"combat":3}
	s.award("social",5)
	s.award("social",5)
	_check(s.mark.resolve==47,"legacy")
	s=_path("edge","abyss")
	var power:=s.mod("power")
	s.exposure=40
	_check(is_equal_approx(s.mod("power"),power+0.25),"abyss power")
	s.award("combat",10)
	_check(s.mark.coins==501,"abyss coin")
	s=_path("edge","crossing")
	s.exposure=70.0
	s.stamina=0
	s.award("exploration",12)
	_check(s.stamina==s.max_stamina and s.exposure==0,"quiet road")
	s=_path("light","pilgrim")
	s.hp=10
	s.stamina=0
	s.mark.daily={"social":0,"crafting":1,"combat":1}
	s.award("social",5)
	_check(is_equal_approx(s.hp,10+s.max_hp*0.2) and is_equal_approx(s.stamina,s.max_stamina*0.2),"pilgrim")
	s=_path("light","mirror")
	var pair:=mark._stock(s)
	mark.act(s,"refund")
	var single:=mark._stock(s)
	for key: String in pair:
		_check(pair[key]==single[key]*2,"mirrored item "+key)

func _effects() -> void:
	for weapon: String in Names.WEAPONS:
		var s:=_fresh()
		s.weapon=weapon
		for i: int in 10:
			s.award("combat",10)
		var base:=s.mod("power")
		var attr: String={"bow":"agi","staff":"int","melee":"str"}[Modes.attribute(weapon)]
		mark.act(s,"focus:"+attr)
		_check(is_equal_approx(s.mod("power")-base,0.03),"scaling "+weapon)
		for i: int in 2:
			var style:=weapon+str(i+1)
			mark.act(s,"style:"+style)
			var changed:=false
			for high: bool in [false,true]:
				s.hp=90 if high else 30
				s.stamina=86 if high else 20
				s.minute=1200 if high else 480
				s.companion="lily" if high else ""
				s.battle.imprint_cd=15.0
				for key: String in ["power","guard","damage","armor","speed","crit","dodge","haste","imprint","resistance","stamina","loot"]:
					if not is_zero_approx(Modes.gain(s,style,key)):
						changed=true
				if not changed:
					var prev: Array=[s.hp,s.stamina,s.battle.imprint_cd]
					s.award("combat",5)
					changed=[s.hp,s.stamina,s.battle.imprint_cd]!=prev
			_check(changed,"stance has effect "+style)

func _duel(weapon: String, variant: String) -> void:
	var run:=Session.new()
	run.begin(2,1927,1)
	var s:=run.s
	if s.count(weapon)==0:
		_check(s.trade({},{weapon:1}),"obtain "+weapon)
	run.combat.act(s,"equip:"+weapon)
	for i: int in 10:
		s.award("combat",15)
	_check(s.level==5 and s.mark.mastery.get(weapon)==5,"practice "+weapon)
	run.mark.act(s,"style:"+weapon+variant)
	var a: String={"bow":"agi","staff":"int","melee":"str"}[Modes.attribute(weapon)]
	for i: int in 5:
		run.mark.act(s,"focus:"+a)
	run.fight("harvest",true)
	var ticks:=0
	while ticks<60*80 and s.mode=="arena":
		var fight:=s.arena
		var dx: float=fight.bx-fight.x
		var move:=Vector2(signf(dx),0) if absf(dx)>35.0 else Vector2.ZERO
		run.step(DT,{"attack":true,"move":move,"dodge":fight.state=="tell" and fight.until<=0.078})
		ticks+=1
	var win: bool=s.mode=="field" and s.claimed.has("duel:harvest:1")
	_check(win,"duel "+weapon+variant)
	wins+=int(win)
	print("  ",weapon," ",Names.STANCES[weapon][0 if variant=="1" else 2]," ",snappedf(ticks*DT,0.01),"s")

func _glyphs() -> void:
	var run:=Session.new()
	run.begin(2,1927,1)
	var s:=run.s
	s.award("exploration",8000)
	s.unlocked=6
	run.mark.act(s,"unlock:hearth:0")
	run.mark.act(s,"carve:hearth:vit")
	_check(s.mark.glyphs.is_empty(),"missing rune")
	_check(s.trade({},{"rune":9}),"fixture stock")
	run.mark.act(s,"set:hearth:vit")
	run.mark.act(s,"carve:forge:vit")
	_check(s.count("rune")==9 and s.mark.sockets.is_empty(),"prerequisites")
	var cap:=s.max_hp
	run.mark.act(s,"carve:hearth:vit")
	run.mark.act(s,"carve:hearth:vit")
	_check(s.max_hp>cap and s.count("rune")==8,"vit first")
	var first:=s.max_hp
	run.mark.act(s,"unlock:light:0")
	run.mark.act(s,"unlock:renewal:0")
	_check(Mark.Glyphs.power(s,"vit")==3 and s.max_hp>first,"adjacency wraps")
	run.mark.act(s,"set:renewal:vit")
	_check(not s.mark.sockets.has("hearth") and Mark.Glyphs.power(s,"vit")==2,"move, no copy")
	run.mark.act(s,"clear:renewal:vit")
	_check(s.mark.sockets.is_empty() and s.max_hp==cap and s.hp==100,"clear without free heal")
	for path: String in Names.STARS:
		if not s.mark.board.has(path):
			run.mark.act(s,"unlock:"+path+":0")
	for id: String in Mark.Glyphs.GLYPHS:
		if id=="vit":
			continue
		run.mark.act(s,"carve:hearth:"+id)
		_check(Mark.Glyphs.power(s,id)==3 and s.mark.sockets.size()==1,"replace "+id)
	_check(s.mark.glyphs.size()==9 and s.count("rune")==0,"all glyphs permanent collection")
	_check(is_equal_approx(s.mod("xp"),0.45) and s.mod("resistance")<0,"corruption trade")
	run.mark.act(s,"set:forge:mastery")
	s.award("combat",10)
	_check(s.mark.training.sword==13,"glyph training")
	run.mark.act(s,"refund")
	_check(s.mark.sockets.is_empty() and s.mark.glyphs.size()==9 and s.mark.resolve==60,"reset keeps glyphs")
	run.mark.act(s,"unlock:hearth:0")
	run.mark.act(s,"set:hearth:vit")
	_check(s.max_hp==first and s.count("rune")==0,"free placement after reset")
