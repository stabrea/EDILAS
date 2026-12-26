extends SceneTree
## Every archive here lives under a private test profile. Simulate two devices
## opening the same export and continuing on different paths.
const Game = preload("res://main.gd")
const Archive = preload("res://core/archive.gd")
const Session = preload("res://core/session.gd")
const Transfer = preload("res://sync/transfer.gd")
var game := Game.new()
var transfer := Transfer.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("EDILAS_QA_"):
		quit(2)
		return
	create_timer(30.0).timeout.connect(func()->void:quit(2))
	run.call_deferred()

func expect(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL transfer choices ",reason)

func copies() -> int:
	var folders := DirAccess.open("user://").get_directories()
	var count := 0
	for folder: String in folders:
		if folder.begins_with("sync_branch_"):count+=1
	return count

func row(prefix: String, label: String = "") -> String:
	for choice: Dictionary in game._file_review.panel().rows:
		if choice.id.begins_with(prefix) and (label.is_empty() or choice.label.contains(label)):return choice.id
	return ""

func stage(bytes: PackedByteArray) -> Dictionary:
	game._title()
	game._action("transfer")
	game._compare_file(bytes)
	expect(game.stack.back()=="root:review_file" and game._file_review.pending(),"file awaits confirmation")
	return game._file_review.panel()

func run() -> void:
	var id := Crypto.new().generate_random_bytes(12).hex_encode()
	var home := "sync_test_town_"+id
	var away := "sync_test_travel_"+id
	var other := "sync_test_neighbor_"+id
	game.testing = true
	game.touch_platform = true
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	var main := Archive.new(home,true)
	game._home_archive = main
	var sim := Session.new()
	sim.begin(2,1927,1)
	sim.s.gold = 124
	expect(main.write(sim.s),"save original")
	var first := transfer.read_record(home,2)
	expect(transfer.import_bytes(first,away,4),"send a copy to another device")
	var count := copies()
	var remote := Archive.new(away,true)
	var guest := remote.read_slot(4)
	guest.gold += 4
	expect(remote.write(guest),"progress on second device")
	var newer := transfer.read_record(away,4)
	var panel := stage(newer)
	expect(panel.body.contains("Later save than Record 02") and panel.body.contains("128g") and panel.body.contains("124g"),"incoming advance against main")
	expect(row("play_copy:")!="" and row("play_here:","Record 02")!="","choose either checkpoint")
	var obsolete := row("play_copy:")
	game._back()
	expect(copies()==count and not game._file_review.pending(),"cancel is read only")
	stage(newer)
	game._select(obsolete)
	expect(game._file_review.pending() and copies()==count,"stale action cannot confirm next review")
	game._select(row("play_copy:"))
	expect(game.s!=null and game.s.gold==128 and copies()==count+1,"keep and play writes one copy")
	var folder := game.archive._directory.get_file()
	expect(folder.begins_with("sync_branch_") and transfer.read_record(home,2)==first,"original remains byte-for-byte intact")
	var branch := Archive.new(folder,true)
	var kept := transfer.read_record(folder,1)
	game._title()
	expect(game._continue_preview.get("folder","")==folder,"Continue follows the chosen copy")
	game._action("transfer")
	game._transfer_mode="web_import"
	game._web_transfer_selected(newer)
	panel=game._file_review.panel()
	expect(panel.body.contains("Same copy as Copy") and row("play_here:","Copy")!="","repeat export finds copy ahead of main")
	expect(row("play_copy:").is_empty() and row("confirm_copy:").is_empty(),"duplicate import has no writing actions")
	game._select(row("play_here:","Copy"))
	expect(game.s and game.s.gold==128 and game.archive._directory.get_file()==folder,"play matching branch directly")
	expect(copies()==count+1 and transfer.read_record(folder,1)==kept,"reopening needs no rewrite")
	# Advance only the original. A duplicate is now related to two local
	# versions. Let the player see the fork and switch back to their main.
	sim.s.gold+=39
	expect(main.write(sim.s),"advance main independently")
	var divergent := transfer.read_record(home,2)
	panel=stage(newer)
	expect(panel.rows.any(func(r:Dictionary)->bool:return r.label=="Play Record 02" and r.detail.contains("Different path") and r.detail.contains("163g")),"both paths visible")
	game._select(row("play_here:","Record 02"))
	expect(game.s and game.s.gold==163 and game.archive==main,"open main from comparison")
	game._title()
	expect(not game._continue_preview.has("folder"),"Continue tracks main again")
	panel=stage(newer)
	var stale := row("play_here:","Copy")
	var local := branch.read_slot(1)
	if not local:
		printerr("FAIL missing branch after review")
		quit(1)
		return
	local.gold=145
	expect(branch.write(local),"another client advances a displayed copy")
	game._select(stale)
	expect(not game.s and not game._file_review.pending() and game.stack.back()=="root:transfer","stale choice returns to shelf")
	expect(copies()==count+1 and branch.read_slot(1).gold==145 and transfer.read_record(home,2)==divergent,"stale choice preserves both paths")
	panel=stage(newer)
	expect(panel.body.contains("Earlier save than Copy") and panel.body.contains("145g"),"newer local copy takes precedence over a fork")
	expect(row("confirm_copy:")!="" and row("play_copy:")!="","deliberately preserving earlier checkpoint remains possible")
	var incoming := row("confirm_copy:")
	var race := "sync_branch_"+Crypto.new().generate_random_bytes(12).hex_encode()
	expect(transfer.import_bytes(newer,race,1),"other client imports during comparison")
	game._select(incoming)
	expect(copies()==count+2 and not game.s and game.stack.back()=="root:transfer","concurrent duplicate safely rejected")
	var separate := Session.new()
	separate.begin(2,1927,1)
	separate.s.gold=124
	expect(Archive.new(other,true).write(separate.s),"same seed with unrelated identity")
	panel=stage(transfer.read_record(other,2))
	expect(row("play_here:").is_empty() and row("play_copy:")!="","seed and gold cannot identify a save")
	game._back()
	game._transfer_mode="import_record"
	game.stack.clear()
	game._transfer_selected(ProjectSettings.globalize_path("user://"+home))
	expect(not game._file_review.pending() and game._transfer_mode.is_empty(),"late folder selection ignored")
	expect(transfer.read_record(home,2)==divergent and transfer.read_record(away,4)==newer,"no progress lost on either device")
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	print("Transfer choices ",checks," checks, ",failures," failures")
	quit(int(failures>0))
