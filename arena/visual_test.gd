extends SceneTree
## Isolated local capture. Run without --headless. Uses no archive slots.
const State = preload("res://core/state.gd")
const Arena = preload("res://arena/arena.gd")
const Actors = preload("res://actors/actors.gd")
const Patterns = preload("res://arena/patterns.gd")
const OUT := "res://arena/captures"
var _actor := Actors.new()
var _arena := Arena.new()
var _s := State.new()
var _canvas := Node2D.new()
var _setup := false
var _failures := 0

func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Use --audio-driver Dummy with a rendering display.")
		quit(2)
		return
	call_deferred("_run")

func _paint() -> void:
	if _setup:
		_arena.draw(_canvas, _s, root.get_visible_rect().size, _actor, false)

func _run() -> void:
	root.add_child(_canvas)
	_canvas.draw.connect(_paint)
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_s.mode = "arena"
	_s.bag = {"sword":1, "hammer":1, "bow":1}
	var output := ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(output)
	var marker := FileAccess.open(OUT + "/.gdignore", FileAccess.WRITE)
	if marker:
		marker.close()
	_setup = true
	for id: String in Patterns.FOES:
		_arena.enter(_s, id)
		_s.place = id
		_s.hp = 90.0
		var large := id in ["herald", "kraken"]
		_arena.set_ui(2.0 if large else 1.0, {})
		for i: int in 122:
			_arena.tick(_s, 1.0/60.0, {"attack":false})
		_canvas.queue_redraw()
		await RenderingServer.frame_post_draw
		await _capture(id)
		if id == "harvest":
			var a: Dictionary = _s.arena
			a.x = 694.0
			a.bx = 500.0
			a.camera = 156.0
			a.facing = -1
			a.phase = 2
			a.move = "roots"
			Patterns.aim(a)
			_canvas.queue_redraw()
			await RenderingServer.frame_post_draw
			await _capture("mirror")
	# Every drawn action, state and clipped zone still addresses valid textures.
	for id: String in Patterns.FOES:
		_arena.enter(_s,id)
		var a: Dictionary = _s.arena
		_s.place = id
		for phase: int in range(1, 1 + Patterns.SCORES[id].size()):
			a.phase = phase
			for move: String in Patterns.SCORES[id][phase-1]:
				a.move = move
				Patterns.aim(a)
				a.span = 1.0
				a.until = 0.48
				for mode: String in ["tell","strike"]:
					a.state = mode
					_canvas.queue_redraw()
					await RenderingServer.frame_post_draw
					if mode == "tell" and move in ["erasure", "edict", "roots"] and id == "source":
						await _capture("source" + str(phase))
					if mode == "tell" and move == "erasure" and id == "sovereign":
						await _capture("reflected")
			if phase == 3 and id in ["kraken","stone","wyrm"]:
				a.state = "rest"
				a.ward = false
				_canvas.queue_redraw()
				await RenderingServer.frame_post_draw
				await _capture("weak_" + id)
	_arena.set_ui(1.0, {})
	var catalog := preload("res://combat/catalog.gd")
	for weapon: String in catalog.WEAPONS:
		_s = State.new()
		_s.mode = "arena"
		_s.place = "source"
		_s.weapon = weapon
		_arena.enter(_s, "source")
		_s.bag = {weapon:1}
		_s.mark = {"mastery":{weapon:5}}
		var strikes := 0
		for tick: int in range(270):
			var a: Dictionary = _s.arena
			var dx: float = a.bx - a.x
			var walk := Vector2(signf(dx) if absf(dx)>26 else 0.0, 0)
			var before: int = a.attack_count
			_arena.tick(_s, 1.0/60.0, {"move":walk,"attack":true})
			if a.attack_count > before or tick % 12 == 0:
				_canvas.queue_redraw()
				await RenderingServer.frame_post_draw
			if a.attack_count > before:
				strikes += 1
				if strikes == 1 and weapon in ["whip","claws","totem","gun","shield"]:
					await _capture("weapon_" + weapon)
			if strikes == 3:
				break
		if strikes < 1:
			push_error("No contact with " + weapon)
			_failures += 1
	print("ARENA_RENDER_COMPLETE ", output, " failures=", _failures)
	quit(_failures)

func _capture(id: String) -> void:
	var img := root.get_texture().get_image()
	if img.is_empty() or img.save_png(OUT + "/" + id + ".png") != OK:
		_failures += 1
		return
	var palette: Dictionary = {}
	for y: int in range(0,img.get_height(),23):
		for x: int in range(0,img.get_width(),23):
			palette[img.get_pixel(x,y)] = true
	if palette.size() < 24:
		push_error("Insufficient visual diversity, possibly missing stage " + id)
		_failures += 1
