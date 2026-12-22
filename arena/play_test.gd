extends SceneTree

## Real renderer and game key mapping with synthetic key events. This script
## creates its own isolated character, never opens or writes a game slot.
const State = preload("res://core/state.gd")
const Arena = preload("res://arena/arena.gd")
const Actors = preload("res://actors/actors.gd")
const Controls = preload("res://ui/controls.gd")
const OUT := "res://arena/captures"
var arena := Arena.new()
var actors := Actors.new()
var controls := Controls.new()
var s := State.new()
var canvas := Node2D.new()
var pressed: Dictionary = {}
var frames := 0
var start := 0
var response := 0
var paused_test := false
var last_guard := false
var airtime := false
var dodged := false
var parried := false
var previous := ""
var samples: Array[float] = []
var last_frame := 0
var finished := false
var elapsed := 0.0

func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Use a rendering driver with --audio-driver Dummy")
		quit(2)
		return
	controls.bind()
	root.add_child(canvas)
	canvas.draw.connect(_draw)
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.bag = {"sword":1}
	s.weapon = "sword"
	s.level = 4
	s.mode = "arena"
	s.place = "harvest"
	s.difficulty = 1
	arena.enter(s,s.place)
	arena.set_ui(1.0,controls.names())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var marker := FileAccess.open(OUT + "/.gdignore", FileAccess.WRITE)
	if marker:
		marker.close()

func _draw() -> void:
	if s.arena.is_empty():
		return
	arena.draw(canvas, s, root.get_visible_rect().size, actors, controls.reduced)
	if start and s.arena.action != "" and response == 0:
		response = Time.get_ticks_usec() - start
	var now := Time.get_ticks_usec()
	if last_frame and frames > 30:
		samples.append(float(now - last_frame) / 1000.0)
	last_frame = now

func _press(code: Key, down: bool) -> void:
	if pressed.get(code,false) == down:
		return
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	pressed[code] = down
	Input.parse_input_event(event)

func _physics_process(dt: float) -> bool:
	if finished or s.arena.is_empty():
		return false
	var a := s.arena
	var dx: float = a.bx - a.x
	var danger: bool = a.state == "tell" and a.until < 0.059
	_press(KEY_D, dx > 34.0)
	_press(KEY_A, dx < -34.0)
	_press(KEY_W, frames == 15)
	_press(KEY_V, danger and a.phase != 2)
	_press(KEY_SPACE, danger and a.phase == 2)
	var attack := frames >= 61 and not danger
	if attack and not start:
		start = Time.get_ticks_usec()
	_press(KEY_F, attack)
	Input.flush_buffered_events()
	var command := controls.read(controls.motion(),Vector2.ZERO,false)
	var result := arena.tick(s, dt, command)
	airtime = airtime or a.y < 232.0
	parried = parried or a.counter > 0.0
	dodged = dodged or a.dash > 0.0
	frames += 1
	elapsed += dt
	canvas.queue_redraw()
	if a.state != previous:
		print("t=%.2f  %s %s  phase=%d  hero=%.0f  boss=%.0f" % [elapsed, a.state, a.move,a.phase,s.hp,a.life])
		previous = a.state
	if frames in [33, 79, 120, 161, 354]:
		call_deferred("_capture",frames)
	if result != "" or frames > 3000:
		finished = true
		for code: int in pressed.keys():
			_press(code, false)
		var ok: bool = result == "won" and airtime and dodged and parried and response > 0
		samples.sort()
		print("ARENA_INPUT ", result, " ticks=", frames, " jump=", airtime, " roll=",dodged,
			" parry=",parried," first attack key to draw request ms=", float(response)/1000.0)
		if samples.size() > 10:
			print("Godot draw intervals ms p50=%.2f p95=%.2f p99=%.2f max=%.2f n=%d" % [
				samples[int(samples.size()*0.50)], samples[int(samples.size()*0.95)],
				samples[int(samples.size()*0.99)], samples.back(), samples.size()])
		quit(0 if ok else 1)
	return false

func _capture(frame: int) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if not image.is_empty():
		image.save_png(OUT + "/run_%03d.png" % frame)
