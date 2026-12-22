extends SceneTree
## Continue and Records must use disposable journeys, including damaged copies.
const Game = preload("res://main.gd")
const Session = preload("res://core/session.gd")

class DatedRecords extends "res://core/archive.gd":
	var times := {1:40,2:40}
	func _modified(slot: int) -> int:
		return times[slot]

var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL title ",label)

func choose(game: Game, id: String) -> bool:
	for button: Button in game.folio.rows:
		if button.get_meta("id","") == id:
			button.pressed.emit()
			return true
	return false

func run() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(1)
		return
	var game := Game.new()
	game.testing = true
	root.add_child(game)
	await process_frame
	var db := DatedRecords.new(game.archive._directory.trim_prefix("user://"),true)
	game._home_archive = db
	game._title()
	expect(game._continue_preview.is_empty(),"empty archive has no Continue")
	game.hud._menu.records.pressed.emit()
	expect(game.stack == ["root:load"] and choose(game,"page:transfer"),"empty records offer transfer")
	expect(game.stack == ["root:load","root:transfer"],"transfer is nested under records")
	game._back()
	game._back()
	expect(game.stack.is_empty() and not DirAccess.dir_exists_absolute(db._directory),"preview never creates a save")

	var fixture := Session.new()
	fixture.begin(2,701,1)
	fixture.move_to("room","home",0)
	expect(db.write(fixture.s),"write farmhouse")
	var home_path := db._path(2,0)
	var home_hash := FileAccess.get_sha256(home_path)
	game._title()
	expect(game.hud._menu.primary.location == "Haven · Farmhouse","room name")
	game.hud._menu.primary.pressed.emit()
	expect(game.s != null and game.s.slot == 2 and not game.paused(),"Continue skips the picker")
	expect(home_hash == FileAccess.get_sha256(home_path) and not FileAccess.file_exists(db._path(2,1)),"preview and Continue preserve both copies")
	game._title()

	# A later slot with a lower number must win on a fresh launch.
	fixture.begin(1,882,1)
	fixture.move_to("dungeon","dungeon0",0,2)
	expect(db.write(fixture.s),"write second floor")
	game._last_main_slot = 0
	game._title()
	game._action("continue")
	expect(game.s == null and game.stack == ["root:load"],"equal timestamps ask instead of guessing")
	db.times[1] = 41
	game._back()
	expect(game._continue_preview.get("slot",0) == 1 and game.hud._menu.primary.location == "Old Mines · Floor 2","select newest checkpoint")
	game.hud._menu.primary.pressed.emit()
	expect(game.s != null and game.s.slot == 1 and game.s.floor_no == 2 and game.stack.is_empty(),"direct dungeon resume")
	game._title()
	game.hud._menu.records.pressed.emit()
	expect(choose(game,"load:2") and game.s != null and game.s.slot == 2,"choose an older record")
	game._title()
	expect(game._continue_preview.get("slot",0) == 2,"remember active record despite a newer neighbor")
	var changed := db.read_slot(2)
	changed.story.ember = true
	changed.flags.resume_story = "ember"
	expect(db.write(changed),"another session changed its checkpoint")
	game._action("continue")
	expect(game.s == null and game.stack == ["root:load"],"stale preview falls back to Records")
	game._back()
	game._action("continue")
	expect(game.s != null and game.s.slot == 2 and game.stack == ["story:ember"],"direct resume keeps pending story")
	game._title()
	var corrupt := FileAccess.open(db._path(2,1),FileAccess.WRITE)
	corrupt.store_string("broken")
	corrupt.close()
	game._title()
	game._action("continue")
	expect(game.s != null and game.s.slot == 2 and not db.warning.is_empty(),"recover verified generation of same record")
	game._title()
	corrupt = FileAccess.open(home_path,FileAccess.WRITE)
	corrupt.store_string("broken")
	corrupt.close()
	game._title()
	game._action("continue")
	expect(game.s == null and game.stack == ["root:load"],"damaged slot does not silently switch journeys")
	expect(choose(game,"load:1") and game.s != null and game.s.slot == 1,"valid neighbor still loadable")
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	print("Title resume checks ", checks, " failures ", failures)
	quit(1 if failures else 0)
