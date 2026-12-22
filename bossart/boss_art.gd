extends RefCounted
## Camera-local pixel animation. All clocks, poses and targeting are supplied
## by the arena. One current layer atlas and one pose sheet stay resident.
const SURFACE := 283.0
const FRAME := Vector2(192, 168)
const FOOT := Vector2(96, 163)
const TRACKS := {
	"idle": Vector2i(0, 6), "tell": Vector2i(6, 5), "strike": Vector2i(11, 5),
	"hurt": Vector2i(16, 2), "shift": Vector2i(18, 3), "death": Vector2i(21, 3),
	"close": Vector2i(24, 6)
}
const BOSSES := ["slime", "harvest", "blight", "stone", "kraken", "wyrm", "sovereign", "herald", "source"]
const DUELS := {"marcus": "yard", "steel": "wyrm", "grimm": "stone", "wanderer": "sovereign"}
const MOTES := {
	"slime": Color("9cedf1"), "harvest": Color("fdeb9d"), "blight": Color("cdf08d"),
	"stone": Color("ffae4e"), "kraken": Color("a6d4e6"), "wyrm": Color("faddbf"),
	"sovereign": Color("dbc0ff"), "herald": Color("fff9ab"), "source": Color("ffb4df"),
	"yard": Color("fffeca")
}

var _scene_id: String = ""
var _actor_id: String = ""
var _layers: Texture2D
var _poses: Texture2D
var _offset: float = 0.0

func _texture(file: String) -> Texture2D:
	var path := "res://bossart/tiles/%s.png" % file
	# Support a fresh source tree launched from the CLI before the editor import.
	# Exports always load Godot's imported texture, never the source bytes.
	if OS.has_feature("editor") and FileAccess.file_exists(path) and not _ready_import(path):
		var source := Image.new()
		if source.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
			return ImageTexture.create_from_image(source)
	return load(path) as Texture2D

func _ready_import(path: String) -> bool:
	# ResourceLoader.exists accepts a .png.import sidecar even when its
	# .ctex is absent on a new checkout. Check the remapped file itself.
	var config := ConfigFile.new()
	if config.load(path + ".import") != OK:
		return false
	var imported: String = config.get_value("remap", "path", "")
	return not imported.is_empty() and FileAccess.file_exists(imported) and FileAccess.get_modified_time(imported) >= FileAccess.get_modified_time(path)

func prepare(id: String) -> void:
	var stage: String = DUELS.get(id.trim_prefix("duel_"), id if id in BOSSES else "yard")
	if _scene_id != stage:
		_layers = _texture(stage + "_stage")
		_scene_id = stage
	if _actor_id != id:
		_poses = _texture(id) if id in BOSSES else null
		_actor_id = id

func draw_stage(canvas: CanvasItem, id: String, ground: float, offset: float, time: float, reduced: bool, boss_phase: int = 1) -> void:
	prepare(id)
	if _layers == null:
		return
	var scroll: float = clampf(offset, 0.0, 200.0)
	_offset = scroll
	var start: Vector2 = Vector2(0, roundf(ground - SURFACE))
	var dest := Rect2(start, Vector2(640, 360))
	canvas.draw_texture_rect_region(_layers, dest, Rect2(roundf(scroll * 0.18), 0, 640, 360))
	canvas.draw_texture_rect_region(_layers, dest, Rect2(688 + roundf(scroll * 0.48), 0, 640, 360))
	var clock: float = 0.0 if reduced else time
	match _scene_id:
		"harvest", "yard":
			_mill(canvas, start, scroll, clock)
		"source":
			_veil(canvas, dest, scroll, clock, boss_phase)
		"kraken":
			if not reduced:
				_whitecaps(canvas, start, scroll, clock)
	if not reduced:
		_atmosphere(canvas, start, scroll, time)
	canvas.draw_texture_rect_region(_layers, dest, Rect2(1440 + roundf(scroll), 0, 640, 360))

func _mill(canvas: CanvasItem, start: Vector2, scroll: float, time: float) -> void:
	var yard: bool = _scene_id == "yard"
	var hub := start + Vector2(578 if yard else 167, 172) - Vector2(roundf(scroll * 0.48), 0)
	var shade := Color("504855" if yard else "683d4b")
	var glint := Color("6c625c" if yard else "884955")
	var frame: float = floorf(time * 12.0) / 12.0
	for i: int in 4:
		var d := Vector2.from_angle(0.64 + i * PI * 0.5 - frame * 0.24)
		var cross_piece := Vector2(-d.y, d.x)
		canvas.draw_line(hub, hub + (d * 52).round(), shade, 2)
		var sail := PackedVector2Array([
			hub + (d * 14).round(), hub + (d * 15 + cross_piece * 8).round(),
			hub + (d * 46 + cross_piece * 9).round(), hub + (d * 50).round()
		])
		canvas.draw_colored_polygon(sail, shade)
		for j: int in range(16, 45, 5):
			canvas.draw_line(hub + (d * j + cross_piece).round(), hub + (d * j + cross_piece * 7).round(), glint)
	canvas.draw_rect(Rect2(hub - Vector2(2, 2), Vector2(5, 5)), shade)

func _whitecaps(canvas: CanvasItem, start: Vector2, scroll: float, time: float) -> void:
	# Glints outside the mast silhouettes stay behind the deck railing.
	for i: int in 30:
		var x: float = fposmod(i * 113.0 - scroll * 0.55 - time * 7.0, 418.0)
		var y: float = 224.0 + (i * 29) % 25
		var width: float = 7.0 + 5.0 * sin(i + time * 1.52)
		canvas.draw_rect(Rect2(start + Vector2(roundf(103 + x), y), Vector2(roundf(width), 1)), Color(0.75, 0.93, 1.0, 0.42))

func _veil(canvas: CanvasItem, dest: Rect2, scroll: float, time: float, phase: int) -> void:
	# The false paradise gives way to the void. The arena lip, all hazards
	# and the Mark's directions remain separate and at full contrast.
	if phase <= 1:
		return
	var center := dest.position + Vector2(347.0 - roundf(scroll * 0.18), 135)
	if phase == 3:
		canvas.draw_rect(dest, Color("0c0819"))
		for i: int in 105:
			var x: float = fposmod(float(i * 233) - scroll * 0.23, 640.0)
			var y: float = fposmod(float(i * i * 11 + 17 * i) - time * 1.7, 285.0)
			var star := Color(0.88, 0.81, 1.0, 0.40 + 0.24 * sin(i + time * 1.6))
			canvas.draw_rect(Rect2(dest.position + Vector2(roundf(x), roundf(y)), Vector2(1 + i % 2, 1)), star)
		for side: float in [-1.0, 1.0]:
			var points := PackedVector2Array()
			for j: int in 9:
				var delta := Vector2(12 * sin(j * 32.0) - 2 * j, j * 17 - 135)
				delta.x *= side
				points.append(center + delta.round())
			canvas.draw_polyline(points, Color("462344"), 2.0)
		return
	if phase >= 4:
		# Five paired crystal facets mark the five recovered artifacts. Leave
		# the center of the road open to read the Warden and Mark at once.
		for sign_x: float in [-1.0, 1.0]:
			for i: int in 5:
				var x: float = 422 + sign_x * (212 + i * 43) - roundf(scroll)
				var base := dest.position + Vector2(x, SURFACE)
				var reach: float = 79 + (i * 47) % 130
				var crown := base + Vector2(27.0 * sign_x, -reach)
				var joint := base + Vector2(5.0 * sign_x, roundf(-reach * 0.40))
				var left := base + Vector2(-20.0 * sign_x, roundf(-reach * 0.35))
				var right := base + Vector2(24.0 * sign_x, roundf(-reach * 0.29))
				var foot := base + Vector2(-13.0 * sign_x, 0)
				var heel := base + Vector2(26.0 * sign_x, 0)
				canvas.draw_colored_polygon(PackedVector2Array([left, crown, right, heel, foot]), Color("541d4a"))
				canvas.draw_colored_polygon(PackedVector2Array([left, crown, joint, foot]), Color("b94e68"))
				canvas.draw_colored_polygon(PackedVector2Array([joint, crown, right]), Color("813456"))
				canvas.draw_polyline(PackedVector2Array([foot, left, crown]), Color("ffd491"), 1.0)
				canvas.draw_polyline(PackedVector2Array([left, joint, right]), Color("da6780"), 1.0)
				canvas.draw_line(joint, crown, Color("e57e7a"))
	var amber := Color("ffdf8d" if phase >= 4 else "ff609b")
	for i: int in 12:
		var direction := Vector2.from_angle(i * TAU / 12.0)
		var bend := Vector2(-direction.y, direction.x) * sin(i * 1.95) * 16.0
		var reach: float = (126.0 if phase >= 4 else 94.0) + 5.0 * sin(i + time)
		var points := PackedVector2Array([
			center + (direction * 66.0).round(),
			center + (direction * 82.0 + bend).round(),
			center + (direction * reach).round()
		])
		canvas.draw_polyline(points, Color(amber, 0.52), 1.0)

func _atmosphere(canvas: CanvasItem, start: Vector2, scroll: float, time: float) -> void:
	# Stable seeds for every mote. Background decoration can never spend game RNG.
	var tint: Color = MOTES[_scene_id]
	var rain: bool = _scene_id == "kraken"
	var sand: bool = _scene_id == "wyrm"
	var fall: bool = _scene_id in ["slime", "herald", "yard"]
	var speed: float = 148.0 if rain else 4.0 if sand else 8.0 if fall else -17.0 if _scene_id == "stone" else -7.0
	var drift: float = -57.0 if rain else -84.0 if sand else -4.0
	for i: int in range(110 if rain else 60):
		var age: float = time * (0.7 + float((i * 11) % 7) * 0.12)
		var y: float = fposmod(float(i * 89) + age * speed, 252.0)
		var x: float = fposmod(float(i * 167) + age * drift - scroll * 0.71 + (0.0 if rain else 8.0 * sin(age + i)), 660.0)
		var p: Vector2 = start + Vector2(roundf(x) - 10, roundf(y) + 12)
		tint.a = (0.34 + 0.23 * sin(time * 1.75 + i)) * minf(1.0, minf(y, 252 - y) / 26.0)
		if rain:
			canvas.draw_line(p, p + Vector2(-3, 8), tint)
		else:
			canvas.draw_rect(Rect2(p, Vector2(7 if sand else 1 + i % 2, 1)), tint)
			if not sand and i % 6 == 1:
				canvas.draw_rect(Rect2(p - Vector2(0, 1), Vector2(1, 3)), tint)

func draw_boss(canvas: CanvasItem, id: String, feet: Vector2, facing: int, state: String,
		phase: float, time: float, reduced: bool, alpha: float = 1.0) -> void:
	if _actor_id != id:
		prepare(id)
	if _poses == null:
		return
	var run: Vector2i = TRACKS.get(state, TRACKS.idle)
	var progress: float = fposmod(time * 0.84, 1.0) if run.x == 0 else clampf(phase, 0.0, 1.0)
	if state == "close":
		# Contact is a function of true displacement. Camera tracking cannot
		# make a stationary boss step or advance a gameplay event.
		progress = fposmod((feet.x + _offset) * float(facing) / 36.0, 1.0)
	var index: int = run.x + mini(run.y - 1, floori(progress * run.y))
	var frame: Rect2 = Rect2(Vector2(index % 6, floori(float(index) / 6.0)) * FRAME, FRAME)
	var rect: Rect2 = Rect2(feet.round() - FOOT, FRAME)
	if state == "rest" and not reduced:
		var settle := sin(PI*clampf(phase/0.24,0,1)) * 0.05
		var stretch := Vector2(1+settle,1-settle)
		rect = Rect2(feet.round()-(FOOT*stretch).round(),(FRAME*stretch).round())
	if facing > 0:
		rect.size.x *= -1.0
	var material := Color.WHITE
	if state == "hurt" and not reduced:
		material = Color(1.16, 0.74, 0.76)
	if state == "death":
		alpha *= 1.0 - smoothstep(0.55, 1.0, progress)
	material.a = clampf(alpha, 0.0, 1.0)
	var width := 38.0 if id != "herald" else 19.0
	var center := Vector2(feet.round().x, SURFACE)
	var shadow := Color(0.05, 0.022, 0.09, 0.41 * material.a)
	canvas.draw_rect(Rect2(center - Vector2(width, 1.0), Vector2(width*2, 3)), shadow)
	canvas.draw_rect(Rect2(center - Vector2(width-9, 2.0), Vector2((width-9)*2, 5)), shadow)
	canvas.draw_texture_rect_region(_poses, rect, frame, material)
