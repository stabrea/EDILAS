extends RefCounted

## Original scenery. One shared texture, projected by the caller in logical pixels.
## The atlas pivot is always the ground contact, including wall and roof pieces.
const Atlas = preload("res://art/frames.gd")
const SOURCE := "res://art/country.png"
const REGIONAL := ["town", "tree", "ore", "herb", "bush", "mushroom", "dungeon", "gate", "ruin", "shrine"]
const ROOM_PROPS := ["hearth", "bed", "chest", "bar", "stove", "brew", "market", "lamp", "workbench", "table", "crate"]

var _paper: Texture2D
var _missing: Dictionary = {}

static func source_image() -> Image:
	var image := Image.new()
	var status := image.load_png_from_buffer(FileAccess.get_file_as_bytes(SOURCE))
	if status != OK:
		push_error("Unable to decode country atlas, error %d" % status)
		return null
	return image

static func _has_texture() -> bool:
	if not ResourceLoader.exists(SOURCE, "Texture2D"):
		return false
	if not OS.has_feature("editor"):
		return true
	# A .png.import descriptor alone makes ResourceLoader.exists() true.
	# Its generated ctex may still be absent in a clean source checkout.
	var metadata := ConfigFile.new()
	if metadata.load(SOURCE + ".import") != OK:
		return false
	var path: String = metadata.get_value("remap", "path", "")
	return not path.is_empty() and FileAccess.file_exists(path)

func _init() -> void:
	# A fresh CLI checkout can precede editor import. Exported builds always
	# use the Godot resource path, including browser builds without raw PNGs.
	if _has_texture():
		_paper = ResourceLoader.load(SOURCE, "Texture2D") as Texture2D
	elif OS.has_feature("editor") and FileAccess.file_exists(SOURCE):
		var image := source_image()
		if image != null:
			_paper = ImageTexture.create_from_image(image)
	if _paper == null:
		push_error("Country atlas missing at " + SOURCE)

func draw_tile(canvas: CanvasItem, pos: Vector2, ground: String, region: int, variant: int, mode: String, tint: Color = Color.WHITE) -> void:
	_paint(canvas, pos, tile_key(ground, region, mode), variant, tint)

func draw_prop(canvas: CanvasItem, pos: Vector2, id: String, region: int = 0, variant: int = 0, mode: String = "field", tint: Color = Color.WHITE) -> void:
	if not id.is_empty():
		_paint(canvas, pos, prop_key(id, region, mode), variant, tint)

func tile_key(ground: String, region: int, mode: String) -> String:
	if mode == "room":
		if ground == "road":
			return "r:road"
		return "r:wall" if ground == "wall" else "r:stone"
	if mode == "dungeon":
		if ground in ["road", "grass", "floor"]:
			return "d:stone:" + str(region)
		return "d:" + ground + ":" + str(region)
	return "f:" + ground + ":" + str(region)

func prop_key(id: String, region: int, mode: String) -> String:
	if id=="washdoor": return "exit"
	if id in REGIONAL:
		return id + ":" + str(region)
	if mode != "field" and id in ROOM_PROPS:
		return "in:" + id
	return id

func _paint(canvas: CanvasItem, pos: Vector2, key: String, variant: int, tint: Color) -> void:
	var frames: Array = Atlas.SPRITES.get(key, [])
	if frames.is_empty() or _paper == null:
		if not _missing.has(key):
			_missing[key] = true
			push_warning("Missing country atlas frame " + key)
		return
	var frame: Array = frames[posmod(variant, frames.size())]
	var size := Vector2(frame[2], frame[3])
	var source := Rect2(Vector2(frame[0], frame[1]), size)
	var target := Rect2(pos.round() + Vector2(frame[4], frame[5]), size)
	canvas.draw_texture_rect_region(_paper, target, source, tint)
