extends SceneTree

const Art = preload("res://bossart/boss_art.gd")

var errors: PackedStringArray = []
var frames: int = 0

func _initialize() -> void:
	var art := Art.new()
	var seen_stages: Array[String] = []
	var seen_sheets: Array[String] = []
	var start := Time.get_ticks_usec()
	var files := Art.BOSSES + Art.DUELS.keys()
	for id: String in files:
		art.prepare(id)
		_check(art._layers != null, "missing layer atlas %s" % id)
		if not seen_stages.has(art._scene_id) and art._layers != null:
			_check_stage(art._scene_id, art._layers)
			seen_stages.append(art._scene_id)
		if Art.BOSSES.has(id):
			_check(art._poses != null, "missing poses %s" % id)
			if art._poses != null:
				_check_sheet(id, art._poses)
				seen_sheets.append(id)
		else:
			_check(art._poses == null, "human duel retained monster %s" % id)
		var layers := art._layers
		art.prepare(id)
		_check(layers == art._layers, "non-idempotent scene %s" % id)
	_check(frames == 270 and seen_stages.size() == 10 and seen_sheets.size() == 9, "catalog incomplete")
	print("BossArt: %d stage atlases, %d actors, %d pose cells, %d defects, %d ms" % [
		seen_stages.size(), seen_sheets.size(), frames, errors.size(), (Time.get_ticks_usec() - start) / 1000])
	for err: String in errors:
		printerr(err)
	quit(0 if errors.is_empty() else 1)

func _check(ok: bool, err: String) -> void:
	if not ok:
		errors.append(err)

func _check_sheet(id: String, texture: Texture2D) -> void:
	var pixels := texture.get_image()
	_check(pixels.get_size() == Vector2i(1152, 840), "%s expected 6x5 cells" % id)
	var seen: Dictionary = {}
	for track: String in Art.TRACKS:
		var run: Vector2i = Art.TRACKS[track]
		var poses: Dictionary = {}
		for index: int in range(run.x, run.x + run.y):
			var cell := Rect2i(Vector2i(index % 6, floori(float(index) / 6.0)) * Vector2i(Art.FRAME), Vector2i(Art.FRAME))
			var image := pixels.get_region(cell)
			var used := image.get_used_rect()
			var failure := "%s %s %d" % [id, track, index]
			_check(not seen.has(index), "track overlap " + failure)
			_check(used.has_area() and used.size.x > 30 and used.size.y > 15, "blank pose " + failure)
			_check(used.position.x > 1 and used.position.y > 1 and used.end.x < cell.size.x - 1 and used.end.y < cell.size.y - 1, "edge bleed " + failure)
			_check(absf(used.end.y - Art.FOOT.y) <= 12, "foot drift " + failure)
			seen[index] = true
			poses[hash(image.get_data())] = true
			frames += 1
		_check(poses.size() >= 2, "frozen action %s %s" % [id, track])

func _check_stage(id: String, texture: Texture2D) -> void:
	var atlas := texture.get_image()
	_check(atlas.get_size() == Vector2i(2288, 360), "wrong stage size " + id)
	var middle := atlas.get_region(Rect2i(688, 0, 752, 360))
	_check(middle.get_used_rect().has_area(), "empty middle " + id)
	for pan: int in [0, 77, 100, 200]:
		for x: int in range(640):
			var sky_x := roundi(pan * 0.18) + x
			var near_x := 1440 + pan + x
			_check(atlas.get_pixel(sky_x, 177).a > 0.99, "gap in skyline " + id)
			_check(atlas.get_pixel(near_x, int(Art.SURFACE)).a > 0.99, "gap in walking surface " + id)
