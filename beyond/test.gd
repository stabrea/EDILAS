extends SceneTree
## Headless session fixtures. Actors are positioned beside points of interest
## deliberately. These are integration checks, not proof of navigation or balance.
const Session = preload("res://core/session.gd")
const State = preload("res://core/state.gd")
const Saves = preload("res://core/archive.gd")
const Rift = preload("res://beyond/rift.gd")
const Book = preload("res://beyond/errands.gd")
const Encounters = preload("res://combat/encounters.gd")
const Dreams = preload("res://beyond/memories.gd")
var game := Session.new()
var temp := "beyond_" + Crypto.new().generate_random_bytes(12).hex_encode()
var archive := Saves.new(temp)
var cases := 0
var failures := 0
var checked_floors := 0

func _initialize() -> void:
	if DirAccess.dir_exists_absolute("user://"+temp):
		quit(1)
		return
	# Defer the run so runtime exceptions in a fixture fail with a watchdog.
	create_timer(45).timeout.connect(_timeout)
	_run.call_deferred()

func _timeout() -> void:
	printerr("Beyond test failed to finish.")
	quit(1)

func _check(ok: bool, description: String) -> void:
	cases += 1
	if not ok:
		printerr("FAIL  ",description)
		failures += 1

func _run() -> void:
	var t := Time.get_ticks_msec()
	_check(_baseline(), "Baseline completed")
	_check(_rift(), "Rift loop completed")
	_check(_errands(), "Errands completed")
	_check(_futures(), "NG+ journeys completed")
	_clear_test_slot()
	print("Beyond | %d assertions | %d floors | %d failures | %d ms" % [cases,checked_floors,failures,Time.get_ticks_msec()-t])
	quit(1 if failures else 0)

func _fresh() -> State:
	game.begin(2,1927,0)
	game.s.level = 21
	game.s.unlocked = 6
	game.s.chapter = 7
	return game.s

func _next_to(id: String) -> void:
	var anchor := game.world.lookup(id)
	if anchor.is_empty():
		_check(false,"Anchor missing "+id)
		return
	game.s.pos = game.safe_point(Vector2(anchor.p) + Vector2.DOWN)
	game.s.region = anchor.region
	_check(game.s.near(id),"Near "+id)

func _round_trip() -> State:
	var before := game.s
	var stored := archive.write(before)
	_check(stored, "Write: "+archive.error)
	if not stored:
		return before
	var restored := archive.read_slot(before.slot)
	_check(restored != null, "Read: "+archive.error)
	if restored == null:
		return before
	_check(restored.flags.beyond == before.flags.beyond, "Exact payment and run state")
	_check(restored.bag == before.bag and restored.gold == before.gold,"Economic snapshot")
	game.restore(restored)
	return restored

# Fixture inventory changes use the same atomic transaction as play so each
# equipment copy remains paired with its instance metadata.
func _reset_bag(s: State, desired: Dictionary) -> void:
	var cost := {}
	var gain := {}
	for item: String in s.bag:
		var delta := int(s.bag[item]) - int(desired.get(item,0))
		if delta > 0:
			cost[item] = delta
	for item: String in desired:
		var delta := int(desired[item]) - int(s.bag.get(item,0))
		if delta > 0:
			gain[item] = delta
	_check(s.trade(cost,gain) and s.bag == desired, "Prepare exact fixture inventory")

func _page(page: String) -> Dictionary:
	var content := game.beyond.panel(game.s,page)
	_check(content.title != "" and content.rows.size() > 0, "Page "+page)
	var ids := {}
	for row: Dictionary in content.rows:
		_check(not ids.has(row.id) and not row.label.is_empty(), "Unique label on %s: %s" % [page,row.id])
		ids[row.id] = true
	return content

func _baseline() -> bool:
	game.begin(2,1201,1)
	var s := game.s
	var snapshot := s.flags.duplicate(true)
	for page: String in ["chronicle","jobs","site:dungeon7","badges","voices","rift","parcels"]:
		_page(page)
	_check(s.flags == snapshot,"Read-only panel queries")
	_check(game.beyond.act(s,"enter:shadow") == "","Reject remote entry")
	_check(game.beyond.act(s,"ring:1:stone:spark:timed") == "","Reject low rank")
	_check(game.beyond.act(s,"fight:source") == "","No early rematch")
	_check(game.beyond.act(s,"medal:gate") == "" and s.mark.resolve == 0,"No premature payment")
	_check(game.beyond.act(s,"answer:dream:a") == "" and s.flags.beyond.dream_choice == "","No early dream")
	s = _round_trip()
	_check(s.flags == snapshot,"Save ordinary game unchanged")
	# Check a real enemy instance at the quietest and loudest tiers.
	s.difficulty = 1
	s.level = 21
	s.unlocked = 3
	_next_to("rift")
	for cmd: String in ["ring:1:stone:bogus:timed","ring:201:stone:spark:timed","ring:1.2:stone:spark:timed","ring:1:stone:spark:altered","resume_rift"]:
		_check(game.beyond.act(s,cmd)=="","Reject "+cmd)
	var before := Encounters.create(s,"test0",Vector2.ZERO,0,"Green Slime")
	_check(game.beyond.act(s,"ring:1:stone:coast:timed") == "do:enter:rift", "First key")
	game.enter("rift")
	var after := Encounters.create(s,"test1",Vector2.ZERO,0,"Green Slime")
	_check(after.hp > before.hp, "Armoured enemies have more HP")
	_check(is_equal_approx(game.beyond.bonus(s,"speed"),0.15),"Movement boon")
	game.beyond.tick(s,12.5)
	s = _round_trip()
	_check(is_equal_approx(s.flags.beyond.run.left,587.5),"Bell clock persists")
	game.fall()
	_check(game.beyond.bonus(s,"speed") == 0,"No boon after death")
	_next_to("rift")
	_check(game.beyond.act(s,"resume_rift") == "do:enter:rift","Free retry")
	game.enter("rift")
	_check(is_equal_approx(s.flags.beyond.run.left,587.5),"No clock reset after death")
	return true

func _solve() -> String:
	var s := game.s
	_next_to("shrine")
	for i in range(50):
		if game.puzzle.solved(s):
			break
		game.puzzle.act(s,"guide")
	_check(game.puzzle.solved(s),"Solve %s / %d" % [s.place,s.floor_no])
	_next_to("stairs")
	checked_floors += 1
	return game.interact(game.world.lookup("stairs"))

func _rift() -> bool:
	var s := _fresh()
	_next_to("rift")
	_check(game.interact(game.world.lookup("rift")) == "go:beyond:rift","Rift route")
	_page("rift")
	_page("burden:1")
	_page("boon:1:pack")
	_page("bell:1:pack:spark")
	_reset_bag(s,{"sword":36})
	var points := int(s.mark.resolve)
	for fps: int in [30,60,120]:
		var clock := {"timed":true,"left":Rift.CLOCK}
		for step: int in range(fps*600-1):
			Rift.tick(s,clock,1.0/fps)
		_check(clock.left>0.0,"Bell still audible one frame before expiry")
		Rift.tick(s,clock,1.0/fps)
		_check(clock.left==0.0,"Exact expiration at %d FPS" % fps)
	for tier: int in range(1, Rift.LIMIT+1):
		if failures >= 10:
			return false
		var risk: String = Rift.BURDENS.keys()[(tier-1)%Rift.BURDENS.size()]
		var gift: String = Rift.BOONS.keys()[(tier-1)%Rift.BOONS.size()]
		var timed := "timed" if tier <= 2 else "silent"
		var command := "ring:%d:%s:%s:%s" % [tier,risk,gift,timed]
		if tier == 2:
			_check(game.beyond.act(s,command) == "","No entry without payment")
			_check(s.flags.beyond.high==1 and s.flags.rift_tier==1,"No tier mutation")
			_reset_bag(s,{"sword":1})
			s = _round_trip()
			_page("parcels")
			for item: String in s.flags.beyond.stock.keys():
				game.beyond.act(s,"claim:"+item)
				var n := s.count(item)
				_check(n > 0, "Claim "+item)
				game.beyond.act(s,"claim:"+item)
				_check(s.count(item) == n,"No duplicate claim")
			_check(s.count("essence")==3, "Fast bonus in escrow")
		if tier == 3:
			s.bag.erase("essence")
			s.bag.crystal = 3
		if tier > 3:
			_reset_bag(s,{"sword":1,"essence":1})
		_check(game.beyond.act(s,command)=="do:enter:rift","Start tier %d" % tier)
		_check(game.beyond.act(s,command)=="","Reject duplicate start")
		if tier == 2:
			_check(s.count("essence") == 2,"One key per tier")
		if tier == 3:
			_check(s.count("crystal")==0,"Crystal substitute")
		game.enter("rift")
		_check(s.floor_no==1 and s.flags.rift_tier == tier, "Fresh first floor")
		game.beyond.tick(s,601.0 if tier == 2 else 1.0)
		_check("Rift" in game.beyond.status(s),"Rift status")
		_check(_solve()=="","First floor")
		if tier == 1:
			_check(s.floor_no==2,"Reached second floor")
			game.leave()
			_check(game.beyond.bonus(s,"guard")==0 and not s.flags.beyond.ticket.is_empty(),"No boon leak")
			s = _round_trip()
			_page("rift")
			_check(game.beyond.act(s,"resume_rift")=="do:enter:rift","Resume paid tier")
			game.enter("rift")
			_check(s.floor_no==2 and s.flags.beyond.run.left==599.0,"Floor and remaining time recovered")
		_check(_solve()=="","Second floor")
		if tier == 200:
			_check(game.world.combat_spawns(Vector2i.ZERO).is_empty() and game.combat.cleared(s),"Empty room can be passed")
			s.difficulty = 1
		var old_gold := s.gold
		_check(_solve()=="go:beyond:receipt","Tier finish %d" % tier)
		s.difficulty = 0
		_check(s.gold > old_gold and s.flags.beyond.high==tier,"Exactly one payment")
		var paid := s.gold
		game.stairs()
		_check(s.gold == paid and s.flags.beyond.ticket.is_empty(),"Duplicate stair")
		if tier == 1:
			_check(s.flags.beyond.stock.essence==3 and s.count("essence")==0,"Overflow")
			s = _round_trip()
			_page("receipt")
		if tier == 2:
			_check(s.count("essence")==3,"Expired bell keeps base reward only")
		if tier == 200:
			_check("WE ARE SORRY" in s.flags.beyond.receipt.body,"Architect apology")
		game.leave()
		_check(game.beyond.act(s,command) == "","No repeating tier")
	_check(s.flags.beyond.seals.size()==6,"All six burdens")
	_check(s.flags.beyond.high==201 and s.mark.resolve >= points + 40,"End tier and Board points")
	s = _round_trip()
	_page("voices")
	_page("voice:201")
	_page("rift")
	_check(Rift.candidates(199)==[200] and Rift.candidates(200)==[201] and Rift.candidates(201).is_empty(),"Bounded final tiers")
	_check(Rift.candidates(22)==[23,25],"Plunge respects memory")
	var before: int = s.mark.resolve
	game.beyond.act(s,"medal:answer")
	game.beyond.act(s,"medal:answer")
	_check(s.mark.resolve==before+1, "Unique badge payment")
	return true

func _errands() -> bool:
	var s := _fresh()
	for id: String in Book.SITES:
		if failures >= 10:
			return false
		var site: Dictionary = Book.SITES[id]
		_next_to(id)
		var action := game.interact(game.world.lookup(id))
		_check(action=="go:beyond:site:"+id,"Anchor route "+id+" got "+action)
		_page("site:"+id)
		_check(game.beyond.act(s,"enter:"+id)=="do:enter:"+id,"Start "+id)
		game.enter(id)
		_check(game.world.floors(id)==site.floors and site.region==s.region,"Consistent geometry")
		for floor_no: int in range(1,site.floors+1):
			var cmd := _solve()
			_check(cmd==("go:beyond:receipt" if floor_no==site.floors else ""),"Journey through "+id)
		game.leave()
		_check(game.beyond.act(s,"grant:"+id)=="","No remote hand-in")
		if site.who=="harold":
			_next_to("tavern")
			game.enter("tavern")
		_next_to(site.who)
		_page("site:"+id)
		var grant := id!="dungeon9"
		var gold := s.gold
		_check(game.beyond.act(s,("grant:" if grant else "pay:")+id)=="page:site:"+id,"Finish "+id)
		game.beyond.act(s,"pay:"+id)
		_check(s.gold == gold + (0 if grant else 180),"One return")
		if grant:
			for key: String in site.bonus:
				_check(is_equal_approx(game.beyond.bonus(s,key),float(site.bonus[key])),"Project "+key)
		_page("site:"+id)
		if site.who=="harold":
			game.leave()
		s = _round_trip()
	_check(s.flags.beyond.settled.size()==7,"All errands")
	_page("badges")
	return true

func _futures() -> bool:
	for partner: String in Dreams.DREAMS:
		var s := _fresh()
		s.social.partner=partner
		s.social.bonds[partner]=1000
		game.enter("home")
		if partner == "wanderer":
			game.rest()
			_check(s.flags.beyond.dream.is_empty(), "Wanderer requires NG+")
			s.cycle = 1
		game.rest()
		_check(s.flags.beyond.dream==partner,"Dream triggered")
		_page("dream")
		_page("dream_answer")
		_check(game.beyond.act(s,"answer:dream:a")=="page:dream","Chose dream")
		game.beyond.act(s,"answer:dream:b")
		_check(s.flags.beyond.dream_choice=="a","One dream")
	for ending: String in Dreams.OPENINGS:
		var prior := _fresh()
		prior.ending=ending
		for cycle: int in range(1,4):
			game.begin(cycle+2,9191+cycle,1,prior)
			var s := game.s
			_check(s.cycle==cycle and s.flags.prior_ending==ending, "NG+ from "+ending)
			_check(s.ending.is_empty() and s.unlocked==0 and s.flags.beyond.high==0,"World reset")
			_check(s.level==prior.level and s.mark.resolve == prior.mark.resolve+20,"Carry Mark")
			_check(game.beyond.act(s,"answer:cycle:a")=="","No early answers")
			_check(is_equal_approx(s.mod("enemy_power"),[0,0.3,0.6,1.0][cycle]),"Cycle pressure")
			s.unlocked=6
			s.ending=ending
			_page("cycle")
			_page("cycle_answer")
			_page("rematch")
			_check(game.beyond.act(s,"answer:cycle:b")=="page:cycle","Resolve cycle")
			_check(game.beyond.act(s,"fight:source")=="do:rematch:source","Post-game replay")
			prior = _round_trip()
	return true

func _clear_test_slot() -> void:
	var folder := "user://"+temp
	if not DirAccess.dir_exists_absolute(folder):
		return
	for slot: int in [2,3,4,5]:
		for generation: int in 2:
			var file := folder.path_join("%d.%d.edilas" % [slot,generation])
			if FileAccess.file_exists(file):
				DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(folder)
