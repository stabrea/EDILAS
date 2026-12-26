extends SceneTree
## Use the real Records sheet and pressed signals, in a disposable QA profile.
const Game = preload("res://main.gd")
const Archive = preload("res://core/archive.gd")
const Session = preload("res://core/session.gd")
const Transfer = preload("res://sync/transfer.gd")
const History = preload("res://sync/history.gd")
var game := Game.new()
var db: Archive
var a := PackedByteArray()
var b := PackedByteArray()
var left := ""
var right := ""
var failures := 0
var checks := 0

func _initialize() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("EDILAS_QA_"):
		quit(2)
		return
	create_timer(40.0).timeout.connect(func()->void:quit(2))
	run.call_deferred()

func check(ok: bool, reason: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL recovery ",reason)

func button(prefix: String, label: String = "") -> Button:
	if prefix=="back":return game.folio.book.find_child("Back",true,false) as Button
	for btt in game.folio.rows:
		if str(btt.get_meta("id")).begins_with(prefix) and (label.is_empty() or btt.accessibility_name.contains(label)):
			return btt
	return null

func press(prefix: String, label: String = "") -> void:
	var btt := button(prefix,label)
	check(btt!=null,"missing "+prefix+" "+label+" on "+str(game.stack))
	if btt:btt.pressed.emit()

func put(path: String, bytes: PackedByteArray) -> void:
	var out := FileAccess.open(path,FileAccess.WRITE)
	if out:
		out.store_buffer(bytes)
		out.close()
	check(FileAccess.get_file_as_bytes(path)==bytes,"write test fixture")

func intact() -> bool:
	return FileAccess.get_file_as_bytes(left)==a and FileAccess.get_file_as_bytes(right)==b

func create_pair() -> void:
	var id := Crypto.new().generate_random_bytes(12).hex_encode()
	db = Archive.new("sync_test_choice_"+id,true)
	var away := Archive.new("sync_test_fork_"+id,true)
	var sim := Session.new()
	sim.begin(2,1927,1)
	check(db.write(sim.s),"make base")
	var transfer := Transfer.new()
	var bytes := transfer.read_record(db._directory.get_file(),2)
	check(transfer.import_bytes(bytes,away._directory.get_file(),2),"legitimate import")
	var other := away.read_slot(2)
	sim.s.gold = 187
	other.gold = 236
	check(db.write(sim.s) and away.write(other),"both devices make progress")
	left = db._path(2,0)
	right = db._path(2,1)
	a = FileAccess.get_file_as_bytes(away._path(2,1))
	b = FileAccess.get_file_as_bytes(right)
	put(left,a)
	check(a!=b and a.decode_u64(12)==b.decode_u64(12),"same generation")
	check(not db.read_slot(2) and db.conflict and not db.write(sim.s),"no automatic winner")
	check(transfer.read_record(db._directory.get_file(),2).is_empty(),"no ambiguous export")
	check(not db.occupied(1) and not db.conflict,"conflict flag is per read")
	game._home_archive = db
	game._title()
	check(game._continue_preview.get("slot",2)==0,"Continue never picks a side")
	game._action("records")

func confirm(side: String, dest: int) -> String:
	press("recover:open:2")
	press("recover:side:",side)
	press("recover:into:","Record %02d"%dest)
	var commit := button("recover:copy:")
	check(commit!=null and game.stack.back()=="root:recover_confirm","confirmation required")
	return str(commit.get_meta("id")) if commit else ""

func test_reviews() -> void:
	check(not button("load:2"),"conflict row replaces ordinary load")
	press("recover:open:2","Compare")
	var first := button("recover:side:","Copy A")
	var second := button("recover:side:","Copy B")
	check(first and second and first.accessibility_description.contains("236g") and second.accessibility_description.contains("187g"),"both balances visible")
	check(first and first.accessibility_description.contains("1927") and first.accessibility_description.contains("Lv."),"identify world and progress")
	press("recover:side:","Copy A")
	check(not button("recover:into:","Record 02"),"cannot select source")
	press("recover:into:","Record 05")
	var commit := button("recover:copy:")
	var stale := str(commit.get_meta("id")) if commit else ""
	press("back")
	press("back")
	press("back")
	check(game.stack.back()=="root:load" and intact() and db.recovery_empty(5),"cancel leaves files untouched")
	var fresh := confirm("Copy A",5)
	game._select(stale)
	game._select(fresh+":"+str(5))
	check(game.s==null and db.recovery_empty(5) and game.stack.back()=="root:recover_confirm","reject stale and malformed confirmation")
	# Even an unselected revision can change between reading and committing.
	var data: Dictionary = bytes_to_var(b.slice(Archive.HEADER,-Archive.DIGEST))
	data.gold+=1
	put(right,db._encode(2,b.decode_u64(12),var_to_bytes(data)))
	press("recover:copy:")
	check(game.s==null and db.recovery_empty(5) and game.stack.back()=="root:load","source change forces review")
	put(right,b)
	confirm("Copy B",5)
	put(right,a)
	put(left,b)
	press("recover:copy:")
	check(not game.s and db.recovery_empty(5),"file swap cannot retarget a choice")
	put(left,a)
	put(right,b)
	confirm("Copy B",5)
	var staged := db._path(5,1)+".writing"
	put(staged,b)
	press("recover:copy:")
	check(game.s==null and not db.occupied(5) and FileAccess.get_file_as_bytes(staged)==b,"staging file protected")
	confirm("Copy B",6)
	var rival := Session.new()
	rival.begin(6,7302,1)
	check(db.write(rival.s),"occupied between preview and confirmation")
	press("recover:copy:")
	check(game.s==null and db.read_slot(6).seed_value==7302 and intact(),"destination race preserves all records")
	confirm("Copy B",7)
	data.gold=-1
	put(right,db._encode(2,b.decode_u64(12),var_to_bytes(data)))
	press("recover:copy:")
	check(game.s==null and db.recovery_empty(7) and not button("recover:open:"),"invalid state cannot be copied")
	check(button("load:2") and db.read_slot(2).gold==236 and db.warning!="","single intact copy follows existing recovery")
	put(right,a)
	game._show()
	check(button("load:2") and not button("recover:open:") and db.read_slot(2).gold==236 and db.warning=="","identical copies load normally")
	put(right,b)
	game._show()

func test_legacy() -> void:
	# Two equally advanced journeys, separated only by a narrative choice.
	var data: Dictionary = bytes_to_var(a.slice(Archive.HEADER,-Archive.DIGEST))
	data.flags.erase(History.FIELD)
	data.story.gate_memory = "bowl"
	var old_a := db._encode(2,1,var_to_bytes(data))
	put(left,old_a)
	data.story.gate_memory = "spoon"
	var old_b := db._encode(2,1,var_to_bytes(data))
	put(right,old_b)
	var source := db.conflicting_records(2)
	if source.size()!=2:
		check(false,"legacy pair recognized")
		return
	game._show()
	for i in 4:await process_frame
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_2
	game.folio.shortcut(key)
	check(game.stack.back()=="root:recover" and not game.s,"record number opens review only")
	var one := button("recover:side:","Copy A")
	var two := button("recover:side:","Copy B")
	check(one and two and one.accessibility_description.contains("Blue bowl") and two.accessibility_description.contains("Bent spoon"),"identify closely matched story choices")
	press("recover:side:","Copy B")
	press("recover:into:","Record 11")
	press("recover:copy:")
	check(game.s and game.s.slot==11 and game.s.story.gate_memory=="spoon","legacy branch restores the memory")
	check(History.compare(History.get_trail(source[1].state),History.get_trail(db.read_slot(11)))=="same","legacy ancestry preserved")
	check(FileAccess.get_file_as_bytes(left)==old_a and FileAccess.get_file_as_bytes(right)==old_b,"legacy bytes preserved")
	game._title()
	put(left,a)
	put(right,b)
	game._action("records")

func test_copy() -> void:
	var source := db.conflicting_records(2)
	if source.size()!=2:
		check(false,"two strict snapshots")
		return
	var trail := History.get_trail(source[1].state)
	var commit := confirm("Copy B",7)
	check(not db.occupied(7) and intact(),"no write before confirmation")
	press("recover:copy:")
	check(game.s and game.s.slot==7 and game.s.gold==187 and intact(),"play the selected branch")
	if not game.s:return
	var reopened := db.read_slot(7)
	check(reopened and History.compare(trail,History.get_trail(reopened))=="same","lineage preserved")
	game._select(commit)
	game.s.gold+=3
	check(db.write(game.s) and db.read_slot(7).gold==190 and intact(),"new receipt owns only the destination")
	game._title()
	check(game._continue_preview.get("slot",0)==7,"Continue follows recovered journey")
	game._action("records")
	confirm("Copy A",12)
	press("recover:copy:")
	check(game.s and game.s.slot==12 and game.s.gold==236 and db.read_slot(7).gold==190 and intact(),"other branch independently playable")
	game._title()
	for slot in range(1,Archive.SLOT_COUNT+1):
		if db.recovery_empty(slot):
			var session := Session.new()
			session.begin(slot,1930,1)
			check(db.write(session.s),"fill empty slot")
	game._action("records")
	press("recover:open:2")
	press("recover:side:","Copy B")
	check(not button("recover:into:") and not button("recover:copy:") and button("back") and intact(),"full records only allow going back")
	check(game.pages.recovery.panel(db,"recover_slot").body.contains("No empty"),"explain full records")

func run() -> void:
	game.testing = true
	game.touch_platform = true
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	create_pair()
	test_reviews()
	await test_legacy()
	test_copy()
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	print("Recovery choice ",checks," checks, ",failures," failures")
	quit(int(failures>0))
