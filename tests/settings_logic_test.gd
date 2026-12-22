extends SceneTree
## Exercise actual title and pause routes with private test preferences and records.
const Game = preload("res://main.gd")
const Controls = preload("res://ui/controls.gd")
var game := Game.new()
var errors := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		printerr("FAIL Settings ",label)

func _initialize() -> void:
	run.call_deferred()

func idle() -> void:
	for frame in 4:
		await process_frame

func row(id: String) -> Dictionary:
	for entry: Dictionary in game.pages.make(game.s,"settings").rows:
		if entry.id == id:
			return entry
	return {}

func tab(name: String) -> void:
	for button: Button in game.folio.book.tabs:
		if button.text == name:
			button.pressed.emit()
			await idle()
			return
	check(false,"missing "+name+" tab")

func run() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		game.free()
		quit(1)
		return
	game.testing = true
	root.add_child(game)
	await idle()
	game._action("options")
	await idle()
	check(game.controls.path.begins_with("user://test_"),"private preferences")
	check(row("difficulty").is_empty() and row("hints").is_empty(),"no record-only settings on title")
	check(row("font").options == ["100%","125%","150%","200%"],"text choices")
	game._select("font:3")
	await idle()
	check(game.controls.text_scale == 2.0 and row("font").value == 3,"direct large text")
	game._select("font:1")
	game._select("dungeon_view:2")
	await idle()
	check(game.controls.text_scale == 1.25 and game.field.dungeon_zoom == 4.0,"direct size and camera")
	for invalid: String in ["font:4","font:-1","font:bad","font:","font:2:3","dungeon_view:3"]:
		game._select(invalid)
	check(game.controls.text_scale == 1.25 and game.controls.dungeon_view == 2,"invalid selections ignored")
	game._select("motion")
	check(game.backdrop.reduced and not game.backdrop.is_processing(),"title motion stops")
	game._select("motion")
	check(not game.backdrop.reduced and game.backdrop.is_processing(),"title motion resumes")
	await idle()
	await tab("Audio")
	var old_panel := game.folio.book
	var sliders := old_panel.find_children("*","HSlider",true,false)
	check(sliders.size() == 4,"audio tab exposes four sliders")
	if sliders.size() == 4:
		sliders[0].value = 41
		await idle()
		check(is_equal_approx(game.music.levels.x,0.41) and old_panel == game.folio.book,"live audio without rebuilding")
		game._select("sound:master")
		check(is_equal_approx(game.controls.master,0.41),"no old volume cycling")
		await tab("Play")
		await tab("Audio")
		sliders = game.folio.book.find_children("*","HSlider",true,false)
		check(sliders.size()==4 and sliders[0].value==41,"audio reflects latest value across tabs")
	await tab("Play")
	game._select("assist")
	await idle()
	check(game.controls.assists and row("assist").value,"timing assist toggles")
	var saved := Controls.new()
	saved.path = game.controls.path
	saved.load_config()
	check(saved.assists and not saved.reduced and saved.dungeon_view==2 and saved.text_scale==1.25 and is_equal_approx(saved.master,0.41),"preferences reload")
	game._resume()
	game.session.begin(1,1927,1)
	game._activate()
	game._open("root:pause")
	game._select("page:settings")
	await idle()
	await tab("Play")
	check(game.s.flags.assist and row("difficulty").value==1 and row("hints").value,"in-game Play preferences")
	game._select("difficulty:2")
	game._select("hints")
	await idle()
	check(game.s.difficulty == 2 and not game.s.flags.hints and game.folio._settings_group=="Play","live record settings stay on their tab")
	check(game.save(false),"synthetic record saved")
	var restored := game.archive.read_slot(1)
	check(restored and restored.difficulty == 2 and not restored.flags.hints,"record settings reload")
	game.s.mode = "arena"
	game._select("difficulty:0")
	check(row("difficulty").is_empty() and game.s.difficulty == 2,"arena difficulty locked")
	game.s.mode = "field"
	await game.music.shutdown()
	game.queue_free()
	await create_timer(.2).timeout
	print("Settings logic ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)
