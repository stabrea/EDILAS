extends SceneTree
## Verify the same interface on creation, existing records and after a restart.
const Game = preload("res://main.gd")
const Appearance = preload("res://actors/appearance.gd")
var game := Game.new()
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL wardrobe ",reason)
		failures += 1

func settle() -> void:
	for i: int in 5:
		await process_frame

func pick(id: String) -> void:
	if is_instance_valid(game.creator):
		for item: Button in game.creator.rows:
			if item.get_meta("id","")==id:
				item.pressed.emit()
				await settle()
				return
	check(false,"action "+id)

func run() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	game.testing = true
	root.add_child(game)
	await settle()
	game.field.use_3d = true
	game._action("start")
	game.folio.rows[0].pressed.emit()
	await settle()
	check(game.creator.visible and game.s == null,"start opens designer")
	var original := game.pages.world_seed
	await pick("reroll")
	check(game.pages.world_seed != original and not game.archive.occupied(1),"reroll is a draft")
	await pick("preset:2")
	await pick("tab:2")
	await pick("cloak:3")
	await pick("difficulty:2")
	var chosen: Dictionary = game.creator.look.duplicate()
	check(chosen.cloak==3 and chosen.outfit==2,"wardrobe updates")
	await pick("begin:2")
	check(game.s != null and game.s.difficulty==2 and game.stack==["story:intro"],"hard journey begins")
	check(Appearance.from_state(game.archive.read_slot(1)) == chosen,"appearance saved at first checkpoint")
	game._resume()
	game._open("root:pause")
	game._select("page:settings")
	game._settings_tab("Play")
	game._select("tailor")
	await settle()
	await pick("outfit:1")
	game._back()
	await settle()
	check(Appearance.from_state(game.s)==chosen and game.stack.back()=="root:settings","cancel wardrobe edits")
	game._select("tailor")
	await settle()
	await pick("outfit:1")
	await pick("wear_style")
	check(Appearance.from_state(game.s).outfit==1,"wear in play")
	game._title()
	game._action("continue")
	await settle()
	check(game.s!=null and Appearance.from_state(game.s).outfit==1 and game.s.difficulty==2,"reload same journey")
	check(not game.archive.occupied(2),"no neighbor writes")
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	print("Creator route ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
