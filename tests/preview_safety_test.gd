extends SceneTree
## Use a write fault at a chosen slot. Never fill the host disk for a test.
const Game = preload("res://main.gd")
const Appearance = preload("res://actors/appearance.gd")

class FaultArchive extends "res://core/archive.gd":
	var fault_slot := 0
	var writes := 0

	func write(state: State, empty_only: bool = false) -> bool:
		writes += 1
		if state.slot == fault_slot:
			error = "Check available storage."
			return false
		return super.write(state,empty_only)

var game := Game.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL ",label)
		failures += 1

func run() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	game.testing = true
	root.add_child(game)
	await process_frame
	var vault := FaultArchive.new("fault_%s_%s" % [OS.get_process_id(),Time.get_ticks_usec()],true)
	game.archive = vault
	game._home_archive = vault
	game.pages.archive = vault
	game._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(vault.writes==0,"title makes no save")
	game._action("start")
	game._select("slot:1")
	await process_frame
	var draft := game.creator
	draft._apply_choice("preset",2)
	var seed_before := game.pages.world_seed
	vault.fault_slot = 1
	draft._commit()
	check(game.s==null and game.session.s==null and not vault.occupied(1),"no unsaved session")
	check(game.creator==draft and draft.visible and draft._failure.visible and draft._accept.text=="Retry","visible retry")
	check(game.pages.world_seed==seed_before and draft.look.outfit==2,"seed and outfit retained")
	game._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(vault.writes==1,"suspending draft cannot commit")
	vault.fault_slot = 0
	draft._commit()
	check(game.stack==["story:intro"] and game.s!=null,"retry enters intro")
	check(vault.writes==2 and vault.read_slot(1).flags.get("resume_story")=="intro","one verified first generation")
	check(Appearance.from_state(vault.read_slot(1)).outfit==2,"outfit persisted")
	game._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(game.stack==["story:intro"],"suspension preserves story")
	game._resume()
	game.s.hp = 77.0
	game._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(game.stack==["root:pause"] and vault.read_slot(1).hp==77.0,"resume point saved during suspension")
	game._open("root:tailor")
	await process_frame
	game._render(0.02)
	check(not game.field.visible and not game.stage.visible,"wardrobe hides world")
	game.creator._apply_choice("outfit",1)
	vault.fault_slot = 1
	game.creator._commit()
	check(is_instance_valid(game.creator) and Appearance.from_state(game.s).outfit==2,"failed tailor does not equip")
	vault.fault_slot = 0
	game.creator._commit()
	game._render(0.02)
	check(game.field.visible and Appearance.from_state(vault.read_slot(1)).outfit==1,"tailor retry saved")
	var original := game.s
	game.pages.branch = true
	game._select("slot:2")
	vault.fault_slot = 2
	game.creator._commit()
	check(game.s==original and game.session.s==original and not vault.occupied(2),"failed next cycle restores parent")
	check(game.save(false) and vault.read_slot(1).hp==77.0,"parent still writable")
	vault.fault_slot = 0
	game.creator._commit()
	check(game.s.slot==2 and game.s.cycle==original.cycle+1 and vault.read_slot(1).cycle==original.cycle,"cycle retry isolated")
	game._resume()
	game.session.move_to("field","",0,1,Vector2(4,5))
	game._dispatch(game.session.eco.gather(game.s,Vector2i(4,6),"fish"))
	check(game.stack==["eco:fish"],"cast from shore")
	var starting_fish: int = game.s.count("fish")
	var casting: String = game.folio.rows[0].get_meta("id")
	game._select(casting)
	var turn: int = game.s.flags.eco.cast.turn
	game._select(casting)
	check(game.s.flags.eco.cast.turn==turn,"stale cast button cannot repeat")
	for i: int in 4:
		if game.stack.is_empty():
			break
		var gauge := game.folio.content.get_node_or_null("Reel")
		check(gauge!=null and gauge.tension==game.s.flags.eco.cast.line and gauge.landed==game.s.flags.eco.cast.progress,"gauge follows actual pull")
		for row: Dictionary in game.folio._source_data.rows:
			if row.id.begins_with("line:") and not row.get("risk",false):
				game._select(row.id)
				break
	check(game.s.count("fish")==starting_fish+1 and game.field.angling.landing>0,"single real landing")
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	print("Preview safety ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
