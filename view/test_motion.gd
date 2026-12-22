extends SceneTree
## Fixed simulation at 60 Hz, sampled at the requested 30/60/120 Hz cadence.
## The observer delegates each call to the actual actor library, then checks
## attack, walk and guard poses in the live renderer. No per-frame teleport.
const Session = preload("res://core/session.gd")
const Field = preload("res://view/field.gd")
const Actors = preload("res://actors/actors.gd")
const TICK := 1.0 / 60.0
const SEGMENT := 76

class Observer:
	extends RefCounted
	var actors := Actors.new()
	var state := ""
	var heading := -1
	var phase := 0.0
	var count := 0

	func draw_actor(canvas: CanvasItem, point: Vector2, id: String, facing: Vector2,
			action: String, at: float, weapon: String, tint: Color, species: String) -> void:
		actors.draw_actor(canvas, point, id, facing, action, at, weapon, tint, species)
		if id == "hero":
			state = action
			heading = Actors.octant(facing)
			phase = at
			count += 1

var renderer := Field.new()
var game := Session.new()
var observer := Observer.new()
var failed := 0
var checks := 0
var directions := {}
var poses := {}
var hz := 60

func _initialize() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		hz = int(OS.get_cmdline_user_args()[0])
	if hz not in [30, 60, 120]:
		quit(2)
		return
	call_deferred("_run")

func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		if failed < 5:
			push_error(reason)

func _run() -> void:
	root.add_child(renderer)
	game.begin(2,1927,1)
	renderer.bind(game.world, observer, game.combat, game.craft)
	var s := game.s
	_check(bool(s.flags.get("ready",false)), "session bootstrap")
	var t := 0
	var ticks := 8 * SEGMENT
	var samples := roundi(ticks * hz / 60.0)
	var signature := PackedVector2Array()
	var start := s.pos
	renderer.refresh(s, {}, "", Vector2i.ZERO, false, false)
	await process_frame
	await process_frame
	for frame in samples:
		var next := floori((frame + 1) * 60.0 / hz)
		var direction_index := floori(float(maxi(next-1, 0)) / SEGMENT)
		var axis := Vector2.DOWN.rotated(TAU * direction_index / 8.0)
		var heading := renderer.direction(axis)
		while t < next:
			var i := t % SEGMENT
			var command := {"move": Vector2.ZERO, "aim": heading}
			if i < 18:
				command.move = heading
			elif i == 26:
				command.attack = true
			elif i >= 50 and i < 68:
				command.move = -heading
			elif i >= 68:
				command.guard = true
			_check(game.step(TICK, command) == "", "unexpected mode change")
			signature.append(s.pos)
			t += 1
			if i == 17:
				_check(s.pos.distance_to(start + heading * (4.1 * 18 * TICK)) < 0.001, "outbound displacement")
			if i == 67:
				_check(s.pos.distance_to(start) < 0.001, "round trip")
		var count_before := observer.count
		renderer.refresh(s, {}, "", Vector2i.ZERO, false, false)
		await process_frame
		_check(observer.count > count_before, "render skipped")
		poses[observer.state] = true
		var b := s.battle
		if b.moving:
			_check(observer.state == "walk", "walk pose")
			var forward := renderer.project(s.pos + s.facing) - renderer.project(s.pos)
			_check(observer.heading == Actors.octant(forward), "walk heading mismatch")
			directions[observer.heading] = true
		elif b.swing > 0:
			_check(observer.state == "attack", "strike pose")
			_check((observer.phase >= 0.5) == (b.windup <= 0.0), "swing phase disagrees with contact")
		elif b.guard:
			_check(observer.state == "block", "guard pose")
		else:
			_check(observer.state == "idle","idle pose")
	_check(directions.size() == 8, "incomplete directional coverage")
	_check(poses.has("walk") and poses.has("attack") and poses.has("block") and poses.has("idle"), "missing pose")
	_check(s.battle.sequence == 8, "unexpected strike count")
	print("Motion %d Hz: %d ticks, %d samples, %d headings, %d swings, path=%d, %d checks, %d failures" %
			[hz, t, samples, directions.size(), s.battle.sequence, hash(signature), checks, failed])
	quit(int(failed > 0))
