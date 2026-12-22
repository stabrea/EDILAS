extends SceneTree
## Integration gate. Arranges a known town in a fresh session, then uses actual
## viewport input and game event routing. Never opens a user's slot namespace.
const Game = preload("res://main.gd")

var game := Game.new()
var failures := 0
var checks := 0

func _initialize() -> void:
	game.testing = true
	_run.call_deferred()

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		printerr("Atlas integration failed: ", label)
		failures += 1

func _tap(code: Key) -> void:
	for pressed: bool in [true, false]:
		var input := InputEventKey.new()
		input.keycode = code
		input.pressed = pressed
		root.push_input(input, true)

func _run() -> void:
	root.add_child(game)
	await process_frame
	var dir := game.archive._directory
	if not dir.begins_with("user://test_%s_" % OS.get_process_id()) or DirAccess.dir_exists_absolute(dir):
		printerr("Refusing a non-fixture or reused archive")
		quit(1)
		return
	game.controls.master = 0.0  # The fixture tests navigation without starting audio voices.
	game.session.begin(2, 73442, 1)
	game._activate()
	await process_frame
	var s := game.s
	var xp := s.xp
	var discovery := var_to_bytes(s.visited)
	_tap(KEY_M)
	var elapsed := s.elapsed
	await process_frame
	await process_frame
	_check(game.paused() and not game.hud.visible and game.atlas.visible, "M opens opaque map")
	_check(s.elapsed == elapsed and s.xp == xp and discovery == var_to_bytes(s.visited), "map freezes time and discovery")
	_tap(KEY_ENTER)
	_check(not game.paused() and s.flags.get("pin") == "home", "first task pin reaches HUD")
	_tap(KEY_M)
	_tap(KEY_ENTER)
	_check(not game.paused() and s.flags.get("pin") == "", "clear pin through the same route")
	game.controls.change("map", KEY_O)
	game.controls.bind()
	_tap(KEY_O)
	_check(game.atlas.visible, "custom map key opens")
	_tap(KEY_O)
	_check(not game.paused(), "custom map key closes")
	# Arrange a surveyed town. This does not assert that the route was walked.
	s.visited.town0 = true
	_tap(KEY_O)
	_tap(KEY_F)
	var start := s.minute
	_tap(KEY_T)
	_check(s.minute == start and game.paused(), "travel confirmation costs no time")
	_tap(KEY_T)
	var target := Vector2(game.session.world.lookup("town0").p) + Vector2(0, 2)
	_check(s.minute == start + 30 and s.pos.distance_to(target) < 1.1, "travel to the town doorway costs 30 minutes")
	_check(not game.paused() and game.hud.visible, "arrival restores field control")
	var record := game.archive.read_slot(2)
	_check(record != null and record.minute == s.minute and record.pos == s.pos, "post-travel checkpoint persisted")
	_check(not game.archive.occupied(1), "does not create slot one")
	for i: int in 2:
		var path := dir.path_join("2.%d.edilas" % i)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(dir)
	game.queue_free()
	await process_frame
	print("Atlas game integration: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
