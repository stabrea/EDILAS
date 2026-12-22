extends SceneTree
## Run with -- --capture in a disposable rendered project to inspect the actual game.
const Game = preload("res://main.gd")
const Session = preload("res://core/session.gd")
var game := Game.new()
var failures := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL Title ",detail)

func _snap(label: String) -> void:
	for i: int in 4:
		await process_frame
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var path := "res://evidence/title-"+label+".png"
		check(root.get_texture().get_image().save_png(path)==OK,"capture "+label)

func _geometry(area: Rect2, density: float) -> void:
	var menu := game.hud._menu
	menu.arrange(area,density)
	var occupied: Array[Rect2] = []
	for item: Button in menu.get_children():
		var box := item.get_rect()
		check(Rect2(Vector2.ZERO,area.size).grow(1.0).encloses(box),"button area "+str([area,item.name,box]))
		check(box.size.y>=48.0*density-0.1 and box.size.x>=48.0*density-0.1,"target "+str([area,item.name,box]))
		for other: Rect2 in occupied:
			check(not box.intersects(other),"overlap "+str([area,item.name,box,other]))
		occupied.append(box)
	check(menu._logo.position.y>=-1.0 and menu._logo.end.y<menu.primary.position.y,"logo bounds "+str([area,menu._logo]))

func _run() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	game.testing = true
	root.add_child(game)
	await _snap("first")
	var menu := game.hud._menu
	check(menu.primary.text == "Begin pilgrimage" and menu.primary.has_focus(),"first launch")
	menu.primary.pressed.emit()
	await _snap("new")
	check(game.stack == ["root:new"] and game.folio.rows.size() >= 1,"new pilgrimage offers empty records")
	game._back()
	menu.credits.pressed.emit()
	await _snap("credits")
	check(game.stack == ["root:credits"],"credits")
	game._back()
	var s := Session.new()
	s.begin(1,1257,1)
	s.move_to("dungeon","dungeon0",0,2)
	check(game.archive.write(s.s),"create sample mine record")
	game._title()
	await _snap("return")
	check(menu.primary.text == "Continue" and menu.primary.location == "Old Mines · Floor 2","returning player location")
	check(menu.primary.has_focus(),"default keyboard focus")
	menu.settings.pressed.emit()
	await _snap("settings")
	check(game.stack == ["root:settings"],"open settings")
	for tab: String in ["Audio","Controls","Update","Play"]:
		var button := game.folio.book.find_child(tab,true,false) as Button
		check(button != null,"settings group "+tab)
		if button:
			button.pressed.emit()
			await _snap(tab.to_lower())
			if tab == "Controls":
				game._select("bind:interact")
				await _snap("capture")
				game._back()
				var touch := InputEventScreenTouch.new()
				touch.pressed = true
				game._input(touch)
				await _snap("touch")
				check(game.folio._source_data.device == "Touch","active touch help")
				var pad := InputEventJoypadButton.new()
				pad.pressed = true
				pad.button_index = JOY_BUTTON_X
				game._input(pad)
				await _snap("pad")
				check(game.folio._source_data.device == "Gamepad","active pad help")
				var key := InputEventKey.new()
				key.pressed = true
				key.keycode = KEY_K
				game._input(key)
				await process_frame
				check(game.folio._source_data.device == "Keyboard & mouse","active keyboard help")
	game._select("font:3")
	await _snap("settings-large")
	game._select("font:0")
	game._back()
	await process_frame
	menu.records.pressed.emit()
	await _snap("records")
	check(game.stack == ["root:load"],"open records")
	check(game.folio.book.size.y < game.folio.size.y*0.86,"records panel fits its contents")
	game._back()
	menu.primary.pressed.emit()
	game._open("root:pause")
	game._open("root:settings")
	await _snap("pause")
	var play := game.folio.book.find_child("Play",true,false) as Button
	if play:
		play.pressed.emit()
		await _snap("in-game")
	game._title()
	# Exercise both layouts independently of the physical test display.
	for returning: bool in [true,false]:
		for factor: float in [1.0,1.5,2.0]:
			game.hud.show_title(returning,factor,"Old Mines · Floor 2")
			game.hud.set_update_available(true)
			_geometry(Rect2(0,0,1280,720),1.0)
			_geometry(Rect2(28,12,1200,690),2.0)
			_geometry(Rect2(0,0,1280,960),4.0)
			_geometry(Rect2(20,20,1220,2130),3.0)
			_geometry(Rect2(60,0,1560,720),1.5)
	game.hud.show_title(true,2.0,"Haven · Farmhouse")
	game.hud.set_update_available(true)
	await _snap("large")
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	print("Title menu ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
