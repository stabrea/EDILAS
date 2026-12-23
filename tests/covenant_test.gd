extends SceneTree
## All contacts are through the same menu IDs offered during play.
const Covenant = preload("res://story/covenant.gd")
const Session = preload("res://core/session.gd")
const State = preload("res://core/state.gd")
const Archive = preload("res://core/archive.gd")
var rite := Covenant.new()
var checks := 0
var failures := 0
var beside := ""

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL covenant ",label)

func action(s: State,page: String,verb: String) -> String:
	for row: Dictionary in rite.panel(s,page).rows:
		if row.id.begins_with("vow:"+verb+":"):
			return row.id
	return ""

func choose(s: State,page: String,verb: String) -> String:
	var id := action(s,page,verb)
	check(not id.is_empty(),page+" offers "+verb)
	return rite.act(s,id)

func site(s: State,key: String) -> void:
	s.mode = "field" if key=="altar" else "room"
	s.place = "" if key=="altar" else "world_tree" if key=="tree" else "hours_palace"
	beside = {"altar":"altar","tree":"yggdrasil","palace":"demon_palace"}[key]
	s.near_fn = func(id: String)->bool: return id==beside

func _initialize() -> void:
	quit(1)
	var game := Session.new()
	game.begin(1,1927,1)
	var s := game.s
	site(s,"altar")
	var snapshot := var_to_bytes([s.story,s.claimed,s.mark,s.flags])
	var prayer := action(s,"altar","lantern")
	var second := action(s,"altar","hearth")
	check(snapshot==var_to_bytes([s.story,s.claimed,s.mark,s.flags]),"menus have no side effects")
	beside=""
	rite.act(s,prayer)
	check(not s.flags.has("covenant"),"must reach the speaker")
	beside="eldric"
	s.battle.aggro=true
	rite.act(s,prayer)
	check(not s.flags.has("covenant"),"no prayer in danger")
	s.battle.aggro=false
	rite.act(s,prayer)
	rite.act(s,second)
	check(is_equal_approx(Covenant.bonus(s,"resistance"),0.20),"chosen blessing")
	check(Covenant.bonus(s,"haste")==0 and action(s,"altar","hearth").is_empty(),"one prayer per day")
	s.day+=1
	check(Covenant.bonus(s,"resistance")==0,"expires naturally")
	rite.act(s,prayer)
	check(Covenant.bonus(s,"resistance")==0,"old button not reusable tomorrow")
	choose(s,"altar","hearth")
	check(is_equal_approx(Covenant.bonus(s,"haste"),0.15),"second blessing")
	site(s,"palace")
	check(rite.panel(s,"palace").sigil==rite.panel(s,"palace").sigil,"same royal seal reused")
	rite.act(s,"vow:accept:palace:%d:%d"%[s.flags.covenant.rev,s.day])
	check(s.flags.covenant.branch=="open","no blind acceptance")
	check(choose(s,"palace","review")=="page:palace:terms","review first")
	var accept := action(s,"palace:terms","accept")
	var refuse := action(s,"palace:terms","refuse")
	rite.act(s,accept)
	rite.act(s,refuse)
	check(s.flags.covenant.branch=="bound" and is_equal_approx(Covenant.bonus(s,"haste"),-0.1),"curse replaces blessing")
	check(not Covenant.reclaim(s),"healthy hero")
	s.hp=0
	check(not Covenant.reclaim(s),"no indoor exploit")
	s.mode="arena"
	check(not Covenant.reclaim(s) and Covenant.bonus(s,"haste")==0,"no arena benefit or penalty")
	for mode: String in ["field","shadow_field","dungeon","field","dungeon","field"]:
		s.mode=mode
		s.hp=0
		s.exposure=100
		var before := var_to_bytes([s.bag,s.gold,s.story,s.travel,s.place,s.pos,s.companion,s.level])
		check(Covenant.reclaim(s) and s.hp==ceilf(s.max_hp/3.0) and s.battle.immune>=2.5 and s.exposure==75,mode+" in-place return")
		check(before==var_to_bytes([s.bag,s.gold,s.story,s.travel,s.place,s.pos,s.companion,s.level]),"progress remains")
		check(not Covenant.reclaim(s),"no duplicate charge")
	check(is_equal_approx(Covenant.bonus(s,"haste"),-0.30) and s.flags.covenant.returns==6,"debt ceiling")
	site(s,"palace")
	check(rite.panel(s,"palace:glass").title=="Hour 6","consequence heard")
	site(s,"tree")
	check(rite.panel(s,"tree").sigil==rite.panel(s,"tree").sigil,"same guardian seal reused")
	choose(s,"tree","meet")
	check(choose(s,"tree","review")=="page:tree:cut","offer free exit")
	var cut := action(s,"tree:cut","cut")
	site(s,"palace")
	rite.act(s,cut)
	check(s.flags.covenant.branch=="bound","root can only be cut beside Ilyra")
	site(s,"tree")
	choose(s,"tree","review")
	choose(s,"tree:cut","cut")
	check(s.flags.covenant.branch=="freed" and is_equal_approx(Covenant.bonus(s,"haste"),0.15),"release resumes existing prayer")
	check(action(s,"tree","orchard").is_empty(),"release cannot re-roll blessing")
	s.day+=1
	choose(s,"tree","orchard")
	check(Covenant.bonus(s,"garden")==1,"orchard blessing")
	s.mode="field"
	s.hp=0
	check(not Covenant.reclaim(s) and Covenant.valid(s.flags),"ordinary mortality restored")
	for ending: String in ["paradise","sacrifice","ascension"]:
		game.begin(1,1927,1)
		s=game.s
		s.ending=ending
		s.flags.deal=true
		site(s,"tree")
		choose(s,"tree","meet")
		site(s,"altar")
		s.minute=1170
		choose(s,"altar","hearth")
		choose(s,"altar","review")
		choose(s,"altar:terms","refuse")
		check(s.flags.covenant.branch=="refused" and s.ending==ending and s.flags.deal,"architect oath and fate preserved")
		site(s,"palace")
		check(action(s,"palace","review").is_empty() and Covenant.valid(s.flags),"refusal persists")
	for invalid: Variant in [null,[],{"branch":"bound"}, {"rev":-1,"branch":"bound","returns":10,"day":0,"prayer":"","met":true}]:
		check(not Covenant.valid({"covenant":invalid}),"invalid record rejected")
	if not OS.get_cmdline_user_args().has("--module-only"):
		if not OS.get_user_data_dir().contains("EDILAS_QA_"):
			return
		_integrated()
	print("Covenant ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func _integrated() -> void:
	var game := Session.new()
	game.begin(1,2026,1)
	check(game.modules.has("covenant"),"routed by session")
	var s := game.s
	var vault := Archive.new("covenant_%d"%Time.get_ticks_usec(),true)
	check(vault.write(s) and not vault.read_slot(1).flags.has("covenant"),"legacy save")
	s.pos=Vector2(game.world.lookup("altar").p)
	var before := s.mod("resistance")
	choose(s,"altar","lantern")
	check(is_equal_approx(s.mod("resistance"),before+0.20),"bonus reaches simulation")
	game.advance(1440-s.minute)
	check(s.day==2 and is_equal_approx(s.mod("resistance"),before),"midnight expires blessing through gameplay clock")
	site(s,"palace")
	choose(s,"palace","review")
	choose(s,"palace:terms","accept")
	game.move_to("field","",0)
	game.restore(s)
	s.mark.board.hearth=2
	s.hp=0
	check(game.step(0.016,{"move":Vector2.ZERO})=="" and s.hp>0 and s.flags.covenant.returns==0,"original rescue goes first")
	s.mark.board.erase("hearth")
	s.hp=0
	var old_gold:=s.gold
	check(game.step(0.016,{"move":Vector2.ZERO})=="" and s.hp>0 and s.gold==old_gold,"lethal step intercepted")
	check(vault.write(s),"bound save "+vault.error)
	var loaded := vault.read_slot(1)
	check(loaded!=null and loaded.flags.covenant.returns==1,"bound return remembered")
	game.restore(loaded)
	site(loaded,"tree")
	choose(loaded,"tree","meet")
	choose(loaded,"tree","review")
	choose(loaded,"tree:cut","cut")
	game.move_to("field","",0)
	game.restore(loaded)
	check(vault.write(loaded) and vault.read_slot(1).flags.covenant.branch=="freed","freedom persists")
	loaded.hp=0
	check(game.step(0.016,{"move":Vector2.ZERO})=="go:root:fallen" and loaded.gold<old_gold,"ordinary fall restored")
	loaded.flags.covenant.returns=-1
	check(not vault.write(loaded) and vault.read_slot(1).flags.covenant.branch=="freed","malformed curse does not replace valid save")
