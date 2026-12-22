extends SceneTree
## Exercise country atlas source, pivot bounds and every reference in the generated maps.
const State = preload("res://core/state.gd")
const Art = preload("res://art/environment.gd")
const Index = preload("res://art/frames.gd")
const World = preload("res://world/world.gd")
const Book = preload("res://craft/book.gd")

var _art := Art.new()
var _world := World.new()
var _state := State.new()
var _frames := 0
var _plans := 0
var _required: Dictionary[String, bool] = {}
var _failures: Array[String] = []

func _initialize() -> void:
	var image := Art.source_image()
	if image == null or _art._paper == null:
		push_error("Atlas did not load.")
		quit(1)
		return
	_audit_frames(image)
	_collect_references()
	for key in _required:
		if not Index.SPRITES.has(key):
			_failures.append("Unresolved environment ID " + key)
	for message in _failures:
		push_error(message)
	print("Country art · %d frames, %d referenced groups across field and %d generated interiors, %d failures" % [_frames, _required.size(), _plans, _failures.size()])
	quit(0 if _failures.is_empty() else 1)

func _audit_frames(image: Image) -> void:
	var sheet := Rect2i(Vector2i.ZERO, image.get_size())
	if _art._paper.get_size() != Vector2(image.get_size()):
		_failures.append("Imported country texture stale. Run Godot --import.")
	for key: String in Index.SPRITES:
		var frames: Array = Index.SPRITES[key]
		if frames.is_empty():
			_failures.append("Empty group " + key)
		for f: Array in frames:
			_frames += 1
			var rect := Rect2i(f[0], f[1], f[2], f[3])
			if not sheet.encloses(rect) or not rect.has_area():
				_failures.append("Atlas overflow " + key)
				continue
			if key.begins_with("f:") or key.begins_with("d:") or key.begins_with("r:"):
				_coverage(image, rect, Vector2i(f[4], f[5]), key)
			elif not image.get_region(rect).get_used_rect().has_area():
				_failures.append("Transparent frame " + key)

func _coverage(image: Image, rect: Rect2i, delta: Vector2i, key: String) -> void:
	# Every projected pixel must be covered exactly once. The two empty 64×32
	# extremal columns are trimmed when packing and accounted for in the pivot.
	var iso := key.begins_with("f:")
	var half := 32 if iso else 16
	for y in range(-16, 16):
		for x in range(-half, half):
			var pixel := rect.position + Vector2i(x, y) - delta
			var covered := rect.has_point(pixel) and image.get_pixelv(pixel).a == 1.0
			var expected := not iso or absi(x * 2 + 1) + absi(y * 4 + 2) < 64
			if covered != expected:
				_failures.append("Broken edge %s at %d, %d" % [key, x, y])
				return

func _collect_references() -> void:
	_world.configure(_state)
	_state.flags.ritual = true
	for id: String in Book.BLOCKS:
		_required[_art.prop_key(id, 0, "field")] = true
	for region in 7:
		for y in range(-16, 16):
			for x in range(-15, 17):
				_tile(_world.tile(Vector2i(x + region * 34, y)))
	var sites := _world.anchors.duplicate()
	for site: Dictionary in sites:
		_anchor(site, "field")
		if site.kind not in ["room", "dungeon", "rift", "shadow"]:
			continue
		_state.place = site.id
		_state.region = site.region
		_state.mode = "room" if site.kind == "room" else "dungeon"
		for number in _world.floors(site.id):
			_state.floor_no = number + 1
			_plans += 1
			_world.configure(_state)
			_tile(_world.interior.wall)
			for cell: Dictionary in _world.interior.cells.values():
				_tile(cell)
			for prop: Dictionary in _world.anchors:
				_anchor(prop, _state.mode)

func _tile(tile: Dictionary) -> void:
	_required[_art.tile_key(tile.ground, tile.region, _state.mode)] = true
	if not tile.object.is_empty():
		_required[_art.prop_key(tile.object, tile.region, _state.mode)] = true

func _anchor(prop: Dictionary, mode: String) -> void:
	if prop.kind != "npc":
		_required[_art.prop_key(prop.art, prop.region, mode)] = true
