extends SceneTree
## Exercise the actual panel and the isolated game input path.
const Game = preload("res://main.gd")
const SettingsPanel = preload("res://ui/settings_panel.gd")
var game := Game.new()
var fails := 0
var checks := 0

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		fails += 1
		printerr("FAIL settings panel ",label)

func _initialize() -> void:
	run.call_deferred()

func settle() -> void:
	for tick: int in 6:
		await process_frame

func click(button: Button) -> void:
	var pt := button.get_global_rect().get_center()
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pt
		event.global_position = pt
		event.pressed = down
		root.push_input(event,true)
		await process_frame
	await settle()

func row(id: String) -> Button:
	for item: Button in game.folio.rows:
		if item.get_meta("id") == id:
			return item
	return null

func tab(label: String) -> void:
	var b := game.folio.book.find_child(label,true,false) as Button
	check(is_instance_valid(b),"tab "+label)
	if b:
		await click(b)
		check(game.folio._settings_group==label,"opened "+label)
		check(game.folio.book is SettingsPanel and game.folio.book.active_tab.name==label,"same settings shell "+label)
		check(row("page:updates")==null and row("page:keys")==null,"no duplicate links in "+label)
		check(game.folio.book.tabs.size() == 5,"one tab per section")
		for choice: Button in game.folio.rows:
			check(choice.tooltip_text.is_empty(),"no obscuring tooltip")
		for item: Button in game.folio.book.tabs:
			check(game.folio.book.get_global_rect().encloses(item.get_global_rect()),"tab inside panel "+item.text)

func run() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(1)
		return
	game.testing = true
	root.add_child(game)
	await settle()
	game._action("options")
	await settle()
	check(game.folio.book is SettingsPanel,"dedicated settings")
	check(game.folio.book.get_rect().end.x < game.folio.size.x*0.5,"scenery visible")
	check(row("font")!=null and row("dungeon_view")!=null and row("motion")!=null,"display section")
	var zoom := row("dungeon_view")
	if zoom:
		var choices := zoom.find_children("*","Button",true,false)
		check(choices.size()==3,"view selector count")
		if choices.size()==3:
			await click(choices[2])
			check(game.controls.dungeon_view==2,"direct camera selection")
			check(root.gui_get_focus_owner()==row("dungeon_view"),"selection preserves focus")
	if row("motion"):
		await click(row("motion"))
		check(game.controls.reduced and game.backdrop.reduced,"motion changes immediately")
		await click(row("motion"))
		check(not game.controls.reduced and not game.backdrop.reduced,"motion restored")
	await tab("Audio")
	if row("sound:music"):
		var bar: HSlider = row("sound:music").get_meta("slider")
		bar.value = 32
	await tab("Play")
	check(row("assist")!=null and row("difficulty")==null,"title settings scope")
	await tab("Audio")
	if row("sound:music"):
		var bar: HSlider = row("sound:music").get_meta("slider")
		check(bar.value==32,"volume after switching tabs")
	await tab("Display")
	await tab("Controls")
	check(row("bind:up") != null and row("bind:attack") != null,"direct bindings")
	await tab("Update")
	check(row("check_update") != null,"direct updater")
	check(game.stack == ["root:updates"],"switching tabs does not extend the stack")
	await tab("Play")
	await tab("Update")
	await click(game.folio.book.find_child("Back",true,false))
	check(game.stack.is_empty(),"back to title")
	game.session.begin(1,1927,0)
	game._activate()
	game._open("root:pause")
	game._open("root:settings")
	await settle()
	var position := game.folio.book.position
	check(absf(game.folio.book.get_rect().get_center().x-game.folio.size.x/2)<2,"pause centered horizontally")
	await tab("Play")
	check(game.folio.book.position==position,"tab strip stays in place")
	check(row("tailor")!=null and row("difficulty")!=null and row("hints")!=null,"record settings in play")
	await tab("Update")
	await tab("Controls")
	check(game.stack==["root:pause","root:keys"],"pause settings has one navigation level")
	await click(game.folio.book.find_child("Back",true,false))
	check(game.stack==["root:pause"],"back to pause")
	await game.music.shutdown()
	game.queue_free()
	await create_timer(.3).timeout
	print("Settings panel checks ",checks," failures ",fails)
	quit(1 if fails else 0)
