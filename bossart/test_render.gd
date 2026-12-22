extends SceneTree
## Standalone display test for the side-view artwork. No session or save.
const Art = preload("res://bossart/boss_art.gd")
var art := Art.new()
var stage := Node2D.new()
var id: String = ""
var phase: int = 1
var pan: int = 0
var face: int = -1
var mode: String = "idle"
var reduced: bool = false
var timings: Array[int] = []
var loads: Array[int] = []
var errors: Array[String] = []

func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Art rendering needs a graphical display")
		quit(2)
		return
	call_deferred("_run")

func _draw() -> void:
	if id.is_empty():
		return
	var start := Time.get_ticks_usec()
	art.draw_stage(stage, id, 283, pan, 3.25, reduced, phase)
	art.draw_boss(stage, id, Vector2(310.0, 283.0), face, mode, 0.60, 3.25, reduced)
	timings.append(Time.get_ticks_usec() - start)

func _run() -> void:
	root.add_child(stage)
	stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage.scale = Vector2(2,2)
	stage.draw.connect(_draw)
	var max_capture := 0
	var results: Dictionary = {}
	var stage_ids := Art.BOSSES + Art.DUELS.keys()
	for current: String in stage_ids:
		id = current
		var start := Time.get_ticks_usec()
		art.prepare(id)
		loads.append(Time.get_ticks_usec() - start)
		for n: int in range(1, 5 if current == "source" else 2):
			phase = n
			for look: int in [-1,1]:
				face = look
				pan = 0 if face < 0 else 200
				reduced = face > 0
				for track: String in Art.TRACKS:
					mode = track
					stage.queue_redraw()
					await RenderingServer.frame_post_draw
					if mode == "idle" and current == "source":
						var pic := root.get_texture().get_image()
						if pic.is_empty():
							errors.append("empty frame")
						else:
							var digest := hash(pic.get_data())
							if results.has(digest):
								errors.append("repeated Source phase or direction %d %d" % [n,look])
							results[digest] = true
						if OS.get_cmdline_user_args().has("--capture") and not pic.is_empty():
							var file := "res://bossart/masters/phase_%d_%d.png" % [n,look]
							if FileAccess.file_exists(file) or pic.save_png(file) != OK:
								errors.append("capture " + file)
							max_capture += 1
	if results.size() != 8 or timings.size() < 224:
		errors.append("incomplete render sweep")
	print(results.size(), " distinct Source views")
	print("Godot ", Engine.get_version_info().string, ", ", RenderingServer.get_video_adapter_name(),
		", ", root.get_visible_rect().size, " logical, ", max_capture, " captures")
	_stats("prepare texture pair, CPU usec", loads)
	_stats("submit stage + actor, CPU usec", timings)
	for err: String in errors:
		printerr(err)
	quit(0 if errors.is_empty() else 1)

func _stats(label: String, samples: Array[int]) -> void:
	samples.sort()
	print(label, " n=", samples.size(), " p50=", samples[ceili(samples.size() * 0.5)-1],
		" p95=", samples[ceili(samples.size() * 0.95)-1],
		" p99=", samples[ceili(samples.size() * 0.99)-1])
