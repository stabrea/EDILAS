extends SceneTree
## Only disposable keyboard configuration. Exercise the same Controls content as a player.
const Game = preload("res://main.gd")
const Controls = preload("res://ui/controls.gd")
var game := Game.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL Controls ",detail)
		failures += 1

func settle() -> void:
	for tick in 5:
		await process_frame

func find_action(id: String) -> Button:
	for b: Button in game.folio.rows:
		if b.get_meta("id","") == id:
			return b
	return null

func tap_key(code: Key) -> void:
	for down: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event,true)
		await process_frame
	await settle()

func _run() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	game.testing = true
	root.add_child(game)
	await settle()
	game._open("root:keys")
	await settle()
	check(game.controls.path.begins_with("user://test_"),"isolated preferences")
	check(game.folio._settings_group=="Controls","Controls tab")
	for action: String in Controls.DEFAULTS:
		if action == "pause":
			continue
		var button := find_action("bind:"+action)
		check(button != null,"action "+action)
		if button:
			check(button.tooltip_text.is_empty() and button.size.y >= 48.0,"clean target "+action)
			check(button.accessibility_name.contains(OS.get_keycode_string(Controls.DEFAULTS[action])),"current binding "+action)
	check(find_action("bind:pause")==null,"pause stays reserved")
	var attack := find_action("bind:attack")
	if attack:
		attack.pressed.emit()
		check(game._rebind=="attack","capture requested")
		await tap_key(KEY_G)
		check(game.controls.keys.attack==KEY_G and game.controls.keys.heavy==KEY_F,"duplicate swaps")
		attack = find_action("bind:attack")
		check(attack.accessibility_name.contains("G"),"new binding shown")
		attack.pressed.emit()
		await tap_key(KEY_ESCAPE)
		check(game.controls.keys.attack==KEY_G and game._rebind.is_empty(),"cancel leaves key unchanged")
		attack = find_action("bind:attack")
		var reset := find_action("reset_keys")
		check(reset != null and reset==game.folio.rows.back(),"restore at end")
		if reset:
			reset.grab_focus()
			reset.button_pressed = true
			check(game.controls.keys.attack==KEY_G and reset.text.contains("Confirm"),"reset confirmation")
			attack.grab_focus()
			check(not reset.button_pressed and game.controls.keys.attack==KEY_G,"leaving cancels reset")
			reset.grab_focus()
			reset.button_pressed = true
			reset.button_pressed = false
			await settle()
			check(game.controls.keys==Controls.DEFAULTS,"confirmed reset")
	for touch: bool in [true,false]:
		game.controls.touch = touch
		game.controls.gamepad = not touch
		game._show()
		await settle()
		check(find_action("page:keys_keyboard")!=null and find_action("bind:attack")==null,"optional keyboard only")
		check(game.folio.rows.size()==1,"no fake controls")
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	print("Control bindings ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
