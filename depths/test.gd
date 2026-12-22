extends SceneTree
## Synthetic ownership and predicate fixtures. See test_walk.gd for input paths.
const State = preload("res://core/state.gd")
const Mines = preload("res://depths/mines.gd")
const Cargo = preload("res://depths/cargo.gd")
const Session = preload("res://core/session.gd")
const World = preload("res://world/world.gd")
const Archive = preload("res://core/archive.gd")
var count := 0
var failed := 0
var s: State
var run := Session.new()
var mine := run.mines
var folder := "probe_" + Crypto.new().generate_random_bytes(12).hex_encode()
var db := Archive.new(folder,true)

func verify(result: bool, reason: String) -> void:
	count += 1
	if not result:
		failed += 1
		printerr("FAIL ",reason)

func _return() -> void:
	s.mode = "field"
	s.region = 0
	s.place = ""
	s.floor_no = 1
	s.pos = Vector2(14,-5)
	s.near_fn = func(id: String) -> bool: return id == "dungeon0"

func _go_floor(n: int) -> void:
	s.mode = "dungeon"
	s.place = "strata"
	s.floor_no = n
	s.region = World.strata_region(n)
	s.near_fn = func(id: String) -> bool: return id in ["stairs","ledger"]

func _page(id: String) -> void:
	var before: Dictionary = s.flags.depths.duplicate(true)
	var panel := mine.panel(s,id)
	verify(not panel.title.is_empty() and not panel.rows.is_empty(),"empty page " + id)
	var ids: Dictionary = {}
	for row: Dictionary in panel.rows:
		verify(row.has("id") and row.has("label") and row.label != "" and not row.id in ids, "duplicate or empty id on "+id)
		ids[row.id] = true
	verify(s.flags.depths == before, "page refresh mutation " + id)

func _reopen(slot: int) -> void:
	var old: Dictionary = s.flags.depths.duplicate(true)
	verify(db.write(s),db.error)
	var fresh := Archive.new(folder,true)
	var next := fresh.read_slot(slot)
	verify(next != null and next.flags.depths == old,"reopen " + fresh.error)
	if next:
		s = next
		run.restore(s)
		if s.mode == "dungeon":
			_go_floor(s.floor_no)
		else:
			_return()
		db = fresh

func _initialize() -> void:
	if DirAccess.dir_exists_absolute("user://" + folder):
		quit(1)
		return
	run.begin(2,1927,1)
	s = run.s
	verify(not mine.allowed(s,6),"not yet unlocked")
	s.unlocked = 1
	s.chapter = 2
	verify(not mine.allowed(s,6),"not near lift")
	_return()
	verify(mine.allowed(s,6),"full first lift")
	verify(mine.act(s,"lower:6:bell") == "do:depth:6","use kit")
	verify(mine.bonus(s,"armor")==0.0,"no leakage")
	for bad: int in [-3,0,1,2,4,5,7,11,116,120,121]:
		verify(not mine.allowed(s,bad),"invalid landing")
	_go_floor(6)
	verify(mine.bonus(s,"armor")==3.0,"bell")
	verify(mine.finish(s).is_empty(),"cannot finish too early")
	_go_floor(20)
	verify(mine.finish(s).is_empty(),"cannot skip two stops")
	_go_floor(26)
	verify(mine.finish(s).is_empty(),"cannot skip chapter")
	var found_text: Dictionary = {}
	for n: int in range(6,121):
		var region := World.strata_region(n)
		if n%5 == 1:
			_return()
			if s.unlocked < region:
				verify(not mine.allowed(s,n),"region gate")
				s.unlocked = region
				s.chapter = region + 1
			_page("lift")
			_page("kit:"+str(n))
			verify(mine.allowed(s,n), "valid new landing")
			verify(mine.act(s,"lower:%d:pick"%n) == "do:depth:%d"%n,"valid pick")
			verify(mine.bonus(s,"yield")==0.0,"pick stays in box")
		_go_floor(n)
		verify(mine.bonus(s,"yield")==1.0,"pick activates "+str(n))
		var item := {"kind":"ledger"}
		verify(mine.inspect(s,item) == "go:mines:ledger:"+str(n),"inspect")
		_page("ledger:"+str(n))
		var old_xp := s.xp
		mine.inspect(s,item)
		verify(s.xp == old_xp,"duplicate XP")
		verify(s.flags.depths.found[n] != "" and not found_text.has(s.flags.depths.found[n]),"distinct record at "+str(n))
		found_text[s.flags.depths.found[n]] = n
		if n%5:
			continue
		verify(mine.finish(s) == "go:mines:hold:"+str(n),"finish "+str(n))
		_page("hold:"+str(n))
		_page("shift:"+str(n))
		old_xp = s.xp
		mine.finish(s)
		verify(s.xp == old_xp,"no second claim")
		_reopen(2)
		if n == 10:
			var pouch := s.bag.duplicate(true)
			s.bag = {"sword":36}
			mine.act(s,"keep:10")
			verify(s.flags.depths.hauls[10] == "sealed" and s.bag == {"sword":36},"full pack keeps cargo")
			s.bag = pouch.duplicate(true)
			mine.act(s,"keep:10")
			verify(s.bag.wood == pouch.wood+8 and s.bag.stone == pouch.stone+4,"claim exactly once")
			var stock := s.bag.duplicate(true)
			mine.act(s,"keep:10")
			mine.act(s,"refund:10")
			mine.act(s,"share:10")
			verify(s.bag==stock and s.flags.depths.hauls[10]=="kept","no duplicate receipt or remote debt")
			_return()
			_reopen(2)
			mine.act(s,"refund:10")
			mine.act(s,"refund:10")
			verify(s.bag == pouch and s.flags.depths.sent.get(1,0)==1,"conserved refund")
		elif not s.flags.depths.restored.has(region):
			mine.act(s,"share:"+str(n))
			verify(s.flags.depths.hauls[n]=="sent","restore")
			var prior: Dictionary = s.flags.depths.duplicate(true)
			mine.act(s,"share:"+str(n))
			verify(s.flags.depths==prior,"no repeat share")
		else:
			mine.act(s,"keep:"+str(n))
			verify(s.flags.depths.hauls[n]=="kept","claim extra stock")
		_return()
		_page("project:"+str(region))
		_reopen(2)
	_page("archive")
	_page("repeat")
	_page("manifest")
	_page("council")
	var d: Dictionary = s.flags.depths
	verify(d.hauls.size()==23 and d.proof.size()==5 and d.found.size()==115 and d.restored.size()==5,"whole ledger")
	for seam: int in Cargo.RESTORE:
		var project: Array = Cargo.RESTORE[seam]
		verify(is_equal_approx(mine.bonus(s,project[2]),project[3]),"project effect "+project[0])
	var filed: Dictionary = d.proof.duplicate()
	d.proof.erase(4)
	verify(mine.act(s,"pledge:charter")=="" and d.verdict.is_empty(),"requires five witnesses")
	d.proof = filed
	for id: String in Cargo.VERDICTS:
		_page("confirm:"+id)
		verify(mine.act(s,"pledge:"+id)=="page:council","council")
		_page("council")
		_page("letter")
		verify(mine.panel(s,"letter").body.ends_with("Nell"),"earned the last letter")
		verify(mine.act(s,"pledge:watch")=="" and d.verdict==id,"no changing verdict")
		d.verdict = ""
	mine.act(s,"pledge:charter")
	_reopen(2)
	verify(mine.bonus(s,"yield")==1.0 and not db.occupied(1) and not db.occupied(3),"final reward on correct slot")
	for i: int in 2:
		var path := "user://%s/2.%d.edilas" % [folder,i]
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute("user://"+folder)
	print("DEEP MINES checks=%d failures=%d  115 pages  23 crates  5 projects  3 verdicts" % [count,failed])
	quit(1 if failed else 0)
