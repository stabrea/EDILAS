extends SceneTree
## Measures frame intervals for a synthetic scene.
const Field = preload("res://view/field.gd")
const State = preload("res://core/state.gd")
const World = preload("res://world/world.gd")
const Actors = preload("res://actors/actors.gd")
const Craft = preload("res://craft/craft.gd")
const Combat = preload("res://combat/combat.gd")
const Catalog = preload("res://combat/catalog.gd")
const Encounter = preload("res://combat/encounters.gd")

var view := Field.new()
var s := State.new()
var globe := World.new()
var actors := Actors.new()
var craft := Craft.new()
var combat := Combat.new()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.add_child(view)
	view.bind(globe, actors, combat, craft)
	globe.configure(s)
	craft.start(s)
	combat.start(s)
	print("Engine %s, %s, %s, viewport %s, v-sync %s" % [Engine.get_version_info().string,
			DisplayServer.get_name(), RenderingServer.get_video_adapter_name(), root.size,
			DisplayServer.window_get_vsync_mode()])
	if DisplayServer.get_name() == "headless":
		print("No renderer. This fixture requires a window.")
		quit(1)
		return
	await _pass("walk", 360)
	# Front-load asset creation. All 200 actors project within the viewport.
	s.pos = Vector2.ZERO
	s.minute = 1250
	s.weather = "storm"
	for i in 200:
		var p := view._grid.inverse(Vector2((i % 20) * 28 - 260, floori(i / 20.0) * 30 - 106))
		var m := Encounter.create(s, "stress%d" % i, p, 0, Catalog.HABITATS[0][i % 5])
		m.moving = true
		s.battle.mobs.append(m)
	await _pass("200 actors + storm", 240)
	s.battle.mobs.clear()
	await _pass("doorways", 150)
	quit()

func _pass(label: String, count: int) -> void:
	var samples: Array[int] = []
	var previous := Time.get_ticks_usec()
	var base_memory := 0
	var draw_calls := 0.0
	var high := 0
	var initial := 0
	for i in range(-30, count):
		var now := Time.get_ticks_usec()
		if i == 0:
			base_memory = int(Performance.get_monitor(Performance.MEMORY_STATIC))
			initial = Engine.get_frames_drawn()
		if i >= 0:
			samples.append(now - previous)
			high += int(now - previous > 100000)
			draw_calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		previous = now
		s.elapsed += 1.0 / 60.0
		match label:
			"walk":
				# View stress: explicit 0.12 tile/frame samples, no collision/logic.
				s.pos = Vector2(i * 0.12 - 8.0, 0.0)
				s.battle.moving = true
			"doorways":
				s.mode = "field" if i % 3 == 0 else "room"
				s.place = "" if s.mode == "field" else "tavern" if i % 3 == 1 else "home"
				globe.configure(s)
				s.pos = globe.spawn()
			_:
				for m: Dictionary in s.battle.mobs:
					m.p = Vector2(m.home) + Vector2(sin(i * 0.12), cos(i * 0.12)) * 0.15
		view.refresh(s, {}, "", Vector2i.ZERO, false, false)
		await process_frame
	samples.sort()
	var end_memory := int(Performance.get_monitor(Performance.MEMORY_STATIC))
	print("%s  n=%d frames=%d  p50/p95/p99/max %.2f / %.2f / %.2f / %.2f ms  >100ms=%d  mean draws=%.1f  static=%d -> %d bytes" %
			[label, count, Engine.get_frames_drawn() - initial, samples[floori(0.50*count)] * 0.001,
			samples[floori(0.95*count)] * 0.001, samples[floori(0.99*count)] * 0.001,
			samples.back() * 0.001, high, draw_calls / count, base_memory, end_memory])
