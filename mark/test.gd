extends SceneTree
## Run: ./godot --headless --path . --script res://mark/test.gd
## No persistent save path, editor or rendering required.
const State = preload("res://core/state.gd")
const Mark = preload("res://mark/mark.gd")
const Book = preload("res://mark/catalog.gd")
var mark := Mark.new()
var checks := 0
var errors := 0
var panels := 0
var combinations := 0

func _check(pass_condition: bool, label: String) -> void:
	checks += 1
	if not pass_condition:
		if errors < 10:
			push_error(label)
		errors += 1

func _fresh() -> State:
	var s := State.new()
	s.mod_fn = mark.bonus
	s.award_fn = mark.award
	mark.start(s)
	return s

func _initialize() -> void:
	_ranks()
	_training()
	_careers()
	_dailies()
	_imprints()
	_board()
	_store()
	_all_pacts()
	_navigation()
	_builds()
	_sigils()
	print("MARK ",checks," checks, ",errors," failures, ",combinations," pact combinations, ",panels," pages")
	quit(1 if errors else 0)

func _ranks() -> void:
	var s := _fresh()
	_check(s.level == 1 and s.xp == 0 and mark.rank(s) == "E" and s.mark.points == 3, "wake")
	var before := var_to_bytes(s.mark)
	mark.act(s,"raise:str")
	mark.act(s,"buy:lesson")
	mark.act(s,"attune:stalker")
	mark.act(s,"job:merchant")
	s.award("unknown",8000)
	s.award("combat",-1)
	_check(before == var_to_bytes(s.mark), "prerequisites")
	for lv: int in range(2,51):
		s.award("crafting",mark.next_xp(s))
		_check(s.level == lv and s.xp == 0, "level " + str(lv))
		if lv in Book.RANKS:
			_check(mark.rank(s)==Book.RANKS[lv], "rank " + str(lv))
		if lv == 3:
			mark.act(s,"raise:vit")
			_check(s.max_hp==102 and s.hp==100 and s.mark.points==8, "vit")
		if lv == 5:
			_check(s.mark.daily.size()==3 and s.mark.coins==100, "D rank")
			# Disable the daily fixture here to isolate level thresholds.
			s.mark.daily = {}
		if lv == 10:
			_check(s.mark.affinity=="weaver","diagnosis")
	_check(s.mark.resolve == 60 and s.mark.points == 149 and s.mark.coins == 500, "grants")
	s.award("combat",8000)
	mark.act(s,"buy:reset")
	_check(s.level==50 and s.xp==0 and s.mark.points==150 and s.max_hp==100 and s.mark.coins==475,"cap")
	mark.act(s,"buy:reset")
	_check(s.mark.coins==475,"redundant refund")
	for i: int in 50:
		mark.act(s,"focus:str")
	_check(s.mark.stats.str==150 and s.mark.points==0 and is_equal_approx(s.mod("power"),0.8325), "soft cap")
	mark.act(s,"raise:agi")
	_check(not s.mark.stats.has("agi"),"overspend")
	mark.act(s,"attune:striker")
	_check(s.mark.affinity=="striker" and s.mark.coins==455 and s.mark.diagnosis=="weaver", "recalibrate")
	mark.act(s,"radiance")
	_check(s.mark.radiance_day==0, "no wasted dawn")
	s.battle.imprint_cd=27.5
	s.stamina=20
	mark.act(s,"radiance")
	_check(s.battle.imprint_cd==0 and s.stamina==s.max_stamina and s.mark.radiance_day==s.day,"S power")
	s.battle.imprint_cd=40.0
	mark.act(s,"radiance")
	_check(s.battle.imprint_cd==40.0,"one dawn per day")

func _training() -> void:
	for weapon: String in Book.WEAPONS:
		var s := _fresh()
		s.weapon = weapon
		mark.act(s,"style:"+weapon+"1")
		_check(s.mark.stances.is_empty(),"early style")
		for i: int in 10:
			s.award("combat",15)
		_check(s.mark.mastery[weapon]==5, "mastery tier")
		mark.act(s,"style:"+weapon+"1")
		_check(s.mark.stances[weapon]==weapon+"1", "stance")
		mark.act(s,"style:"+weapon+"2")
		_check(s.mark.stances[weapon]==weapon+"2", "other stance")
		for i: int in 50:
			s.award("combat",30)
		_check(s.mark.mastery[weapon]==20 and mark.skill_level(s,"combat")==25, "mastery cap")
	var s := _fresh()
	s.award("social", 150)
	mark.act(s,"job:merchant")
	mark.act(s,"job:farmer")
	_check(s.mark.career=="merchant" and s.mod("discount")>=0.1,"daily choice")
	s.day += 1
	mark.day(s)
	mark.act(s,"job:farmer")
	_check(s.mark.career=="farmer" and s.mod("garden")==1,"switch role")

func _careers() -> void:
	for id: String in Book.CAREERS:
		var s:=_fresh()
		s.award("social",150)
		mark.act(s,"job:"+id)
		var skill: String=Book.CAREERS[id][1]
		_check(mark.career_level(s,id)==1,"new job "+id)
		s.award(skill,647)
		_check(mark.career_level(s,id)==9 and not s.mark.mastered_career,"ranks "+id)
		s.award(skill,1)
		_check(mark.career_level(s,id)==10 and s.mark.mastered_career,"master "+id)
		s.mode="dungeon"
		s.companion="lily"
		s.craft.buffs={"heart":true}
		s.hp=s.max_hp*0.25
		s.minute=1250 if id=="shadow" else 600
		var key: String={"farmer":"speed","miner":"armor","warrior":"power","scholar":"imprint","merchant":"discount","alchemist":"power","architect":"yield","shadow":"power","beast":"haste"}[id]
		var active:=s.mod(key)
		s.mark.mastered_career=false
		_check(active>s.mod(key), "talent "+id)
		s.mark.mastered_career=true
		s.day+=1
		mark.act(s,"job:"+("scholar" if id!="scholar" else "miner"))
		_check(not s.mark.mastered_career and mark.career_level(s,id)==10,"previous vocation held "+id)

func _dailies() -> void:
	var a := _fresh()
	var b := _fresh()
	a.award("exploration", 150)
	b.award("exploration", 150)
	_check(a.mark.daily == b.mark.daily and a.mark.daily.size()==3,"seeded vows")
	var ids: Array = a.mark.daily.keys()
	for id: String in ids:
		for i: int in Book.TASKS[id][1]:
			a.award(id,1)
			a.mark = bytes_to_var(var_to_bytes(a.mark))
			mark.day(a)
			_check(a.mark.daily[id] == i+1,"reload stays")
	_check(a.mark.resolve==1 and a.mark.coins==120,"all daily rewards")
	for id: String in ids:
		a.award(id,1)
	_check(a.mark.resolve==1 and a.mark.coins==120,"no duplicate payouts")
	a.day += 1
	mark.day(a)
	_check(a.mark.daily.values()==[0,0,0],"fresh day")
	a.day += 1
	mark.day(a)
	_check(a.mark.resolve==1 and a.mark.coins==120,"no absence penalty")

func _imprints() -> void:
	var bargain := _fresh()
	bargain.unlocked = 6
	bargain.flags.deal = true
	bargain.award("social",50)
	_check(bargain.mark.imprint=="phase" and bargain.mark.training.is_empty(), "deal grants power without kill")
	var coins: int = bargain.mark.coins
	mark.won(bargain,"sovereign")
	_check(bargain.mark.coins==coins,"single deal grant")
	var s := _fresh()
	s.flags.deal = true
	for boss: String in Book.GATES:
		mark.won(s,boss)
		var snapshot := var_to_bytes([s.mark,s.xp,s.level])
		mark.won(s,boss)
		_check(snapshot==var_to_bytes([s.mark,s.xp,s.level]),"no duplicate "+boss)
		s.battle.imprint_cd = 8.0
		mark.act(s,"equip:" + Book.GATES[boss])
		_check(s.mark.imprint==Book.GATES[boss] and s.battle.imprint_cd==8.0,"equip without reset")
	_check(s.mark.imprints.size()==6 and s.mark.resolve>=30,"all imprints")
	s.mark.career_day = 5
	s.day = 1
	s.cycle += 1
	var old_points: int = s.mark.resolve
	mark.new_cycle(s)
	mark.new_cycle(s)
	_check(s.mark.resolve==old_points+20 and s.mark.free_reset and s.mark.imprints.size()==6 and s.mark.wins.is_empty() and s.mark.career_day==0,"new cycle")

func _board() -> void:
	var s := _fresh()
	s.award("combat",15)
	s.award("combat",8000)
	mark.act(s,"unlock:edge:0")
	_check(s.mark.board.is_empty(),"star region gate")
	mark.act(s,"unlock:hearth:0")
	mark.act(s,"unlock:hearth:0")
	_check(s.mark.resolve==57 and s.max_hp==115,"stale star")
	mark.act(s,"unlock:hearth:1")
	s.hp = -2
	_check(mark.rescue(s) and s.hp==29,"blessing")
	s.hp = 0
	_check(not mark.rescue(s),"spent blessing")
	s.day += 1
	_check(mark.rescue(s),"blessing refreshed")
	mark.act(s,"refund")
	_check(s.mark.resolve==60 and s.mark.coins==450 and s.max_hp==100,"full return")
	s.unlocked = 6
	for id: String in Book.STARS:
		mark.act(s,"unlock:"+id+":0")
		mark.act(s,"unlock:"+id+":1")
	_check(s.mark.board.size()==6 and s.mark.resolve==0,"bounded spending")
	_check(s.mod("imprint")>=0.15 and s.mod("damage")==3,"star mods")

func _store() -> void:
	var s := _fresh()
	s.award("fishing",8000)
	mark.act(s,"buy:weekly")
	_check(s.mark.coins==500 and s.mark.weekly==-1,"bag rejected")
	s.trade_fn = func(_s: State, _cost: Dictionary, _gain: Dictionary, _gold: int) -> bool: return true
	mark.act(s,"buy:weekly")
	mark.act(s,"buy:weekly")
	_check(s.mark.coins==470 and s.mark.weekly==0,"weekly cap")
	s.hp=10
	s.battle.aggro=true
	mark.act(s,"buy:heal")
	_check(s.hp==10 and s.mark.coins==470, "combat bypass")
	s.battle.aggro=false
	mark.act(s,"buy:heal")
	mark.act(s,"buy:heal")
	_check(s.hp==s.max_hp and s.mark.coins==460,"heal once")
	mark.act(s,"buy:lesson")
	mark.act(s,"buy:lesson")
	s.award("exploration", 5)
	_check(s.mark.skills.exploration==10 and s.mark.lesson==7 and s.mark.coins==430,"scroll")

func _all_pacts() -> void:
	var s := _fresh()
	s.award("crafting",15)
	s.award("crafting",8000)
	mark.won(s,"harvest")
	mark.act(s,"swear:frailty:0")
	_check(s.mark.pacts.is_empty(), "blocked without Awakening")
	s.flags.awakened=true
	mark.act(s,"swear:frailty:0")
	_check(s.mark.pacts.is_empty(), "blocked away from hearth")
	s.mode="room"
	s.place="home"
	mark.act(s,"swear:architect:0")
	_check(s.mark.pacts.is_empty(), "architect gate")
	s.cycle=2
	mark.act(s,"swear:frailty:0")
	mark.act(s,"swear:blood:0")
	_check(is_equal_approx(s.mod("xp"),0.6875) and s.hp==50 and s.max_hp==50, "pact product")
	mark.act(s,"release:frailty")
	_check(s.hp==50 and s.max_hp==100 and is_equal_approx(s.mod("xp"),0.35), "release")
	var old_practice: int = s.mark.training.sword
	s.award("combat",10)
	s.award("combat",10)
	_check(s.mark.training.sword==old_practice+25,"Blood mastery uses fractional carry")
	mark.act(s,"release:blood")
	mark.act(s,"swear:silence:0")
	_check(s.mark.imprint=="", "silenced")
	mark.act(s,"release:silence")
	_check(s.mark.imprint=="vine", "voice")
	var count := 1
	for v: Array in Book.PACTS.values():
		count *= int(v[1])+1
	for n: int in count:
		var cursor := n
		var expected := 1.0
		for key: String in Book.PACTS:
			var levels := int(Book.PACTS[key][1])+1
			var target := cursor%levels
			cursor = floori(cursor/float(levels))
			if target == 0:
				mark.act(s,"release:"+key)
			while mark.pact(s,key)<target:
				var old := mark.pact(s,key)
				mark.act(s,"swear:"+key+":"+str(old))
				if mark.pact(s,key)==old:
					_check(false,"pact did not activate")
					return
			if target > 0:
				var factor: float = {"frailty":1.25,"fury":1.2,"silence":1.25,"blood":1.35,"time":1.2,"architect":2.0}.get(key,1.0)
				expected *= pow(factor,target)
		combinations += 1
		_check(is_equal_approx(1+s.mod("xp"),expected),"pact xp combination "+str(n))
		for key: String in s.mark.bonus:
			_check(is_finite(s.mod(key)),key)
	_clear_pacts(s)
	_check(s.mod("xp")==0.0 and s.mark.imprint=="vine" and s.hp==50,"pacts cleared")

func _clear_pacts(s: State) -> void:
	for key: String in Book.PACTS:
		mark.act(s,"release:"+key)

func _navigation() -> void:
	var s := _fresh()
	_pages(s)
	s.award("combat",8000)
	s.flags.awakened=true
	s.unlocked=6
	s.mode="room"
	s.place="home"
	s.cycle=2
	for id: String in Book.GATES:
		mark.won(s,id)
	mark.act(s,"unlock:hearth:0")
	_pages(s)

func _pages(s: State) -> void:
	var before := var_to_bytes(s.mark)
	var pending: Array[String] = ["sheet"]
	var done: Dictionary = {}
	while not pending.is_empty():
		var name: String = pending.pop_back()
		if name in done:
			continue
		done[name]=true
		var page := mark.panel(s,name)
		panels+=1
		_check(not page.rows.is_empty() and not page.body.is_empty() and not page.title.is_empty(),"complete page "+name)
		var ids: Dictionary = {}
		for row: Dictionary in page.rows:
			_check(row.id!="" and row.label!="" and not ids.has(row.id),"unique rows "+name)
			ids[row.id]=true
			if row.id.begins_with("page:"):
				pending.append(row.id.trim_prefix("page:"))
	_check(before==var_to_bytes(s.mark),"read only panels")

func _builds() -> void:
	for build: Array in [["warrior","str","sword"],["shadow","agi","bow"],["architect","int","staff"]]:
		var s := _fresh()
		s.award("social",150)
		s.weapon=build[2]
		mark.act(s,"job:"+build[0])
		for i: int in 5:
			mark.act(s,"focus:"+build[1])
		print("L5 ",build," power ",s.mod("power")," speed ",s.mod("speed")," build ",s.mod("build")," quality ",s.mod("quality"))

func _sigils() -> void:
	var s:=_fresh()
	var chart:=Image.create(4*60,2*60,false,Image.FORMAT_RGBA8)
	chart.fill(Color("0c1b22"))
	var previous:=PackedByteArray()
	s.unlocked=6
	for i: int in 8:
		s.level=[1,5,13,21,31,41,50,50][i]
		if i==5:
			s.mark.board={"hearth":2,"current":1}
		if i==6:
			s.mark.pacts={"iron":1,"fury":2,"silence":1}
		if i==7:
			s.ending="sacrifice"
			s.mark.pacts={}
		var badge:=Mark.Sigil.render(s)
		_check(badge.get_data()!=previous,"distinct badge")
		previous=badge.get_data()
		chart.blit_rect(badge,Rect2i(0,0,58,58),Vector2i(1+60*(i%4),1+60*floori(i/4.0)))
	if "--proof" in OS.get_cmdline_user_args():
		chart.resize(960,480,Image.INTERPOLATE_NEAREST)
		var path:="res://evidence/mark-study.png"
		if not FileAccess.file_exists(path):
			_check(chart.save_png(path)==OK,"badge contact sheet")
