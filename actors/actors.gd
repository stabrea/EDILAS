extends RefCounted
## All poses use the actor's foot anchor. Callers own animation time and facing.
## No gameplay state or timers live in the sprite library.

const Atlas = preload("res://actors/atlas.gd")
const Cloak = preload("res://actors/cloak.gd")
var pilgrim_style := 0
const Species = preload("res://actors/species.gd")
const PORTRAITS = [
	"hero", "marcus", "martha", "lily", "thomas", "garrett", "eldric", "elena",
	"rosalind", "silas", "harold", "grimm", "steel", "wanderer", "spirit", "green",
	"harbor", "seer", "herald", "grandmother"
]
const INK_SHADOW := Color(0.075, 0.046, 0.107, 0.24)
var _sheets: Dictionary[String, Texture2D] = {}
var _faces: Dictionary[String, AtlasTexture] = {}
var _gear: Dictionary[String, int] = {}
var _wildlife: Dictionary[String, int] = {}
const REGIONAL_CELL = [52, 56, 17, 26, 46]

static func page_for(weapon: String) -> String:
	return Atlas.PAGES[floori(maxi(0, Atlas.WEAPONS.find(weapon)) / 6.0)]

static func kit_for(weapon: String, dir: int) -> int:
	return 8 * (maxi(0, Atlas.WEAPONS.find(weapon)) % 6) + dir

func _texture(sheet: String) -> Texture2D:
	if sheet in Atlas.PAGES:
		var now := Engine.get_frames_drawn()
		_gear[sheet] = now
		if _gear.size() > 1 and now % 60 == 0:
			for page: String in _gear.keys():
				if now - _gear[page] > 120:
					_sheets.erase(page)
					_gear.erase(page)
	if sheet.begins_with("region"):
		# Keep recently drawn regions warm across biome boundaries. Never evict
		# another sheet in use in the same encounter.
		var frame := Engine.get_frames_drawn()
		_wildlife[sheet] = frame
		if _wildlife.size() > 2:
			for other: String in _wildlife.keys():
				if frame - _wildlife[other] > 60:
					_sheets.erase(other)
					_wildlife.erase(other)
	if not _sheets.has(sheet):
		var path := "res://actors/%s.png" % sheet
		if ResourceLoader.exists(path):
			_sheets[sheet] = load(path) as Texture2D
		else:
			# Supports running from a pristine checkout before editor import.
			var image := Image.new()
			if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
				push_error("Missing actor sheet " + path)
				return null
			_sheets[sheet] = ImageTexture.create_from_image(image)
	return _sheets[sheet]

func portrait(id: String) -> Texture2D:
	var index := PORTRAITS.find(id)
	if index < 0:
		return null
	if not _faces.has(id):
		var cut := AtlasTexture.new()
		cut.atlas = _texture("portraits")
		cut.region = Rect2((index % 5) * 64, floori(index / 5.0) * 64, 64, 64)
		cut.filter_clip = true
		_faces[id] = cut
	return _faces[id]

static func octant(v: Vector2) -> int:
	if v.is_zero_approx():
		return 0
	return posmod(roundi(atan2(v.x, v.y) / (PI / 4.0)), 8)

static func _index(sheet: String, group: int, state: String, phase: float) -> int:
	var data: Array = Atlas.CLIPS[sheet]
	var clip: Array = data[1][state]
	var i := mini(int(clip[1]) - 1, floori(clampf(phase, 0.0, 1.0) * float(clip[1])))
	# Companions blink briefly, with an open-eyed hold on the middle pose.
	if state == "idle" and sheet in ["pilgrim", "haven", "guests", "staff"]:
		i = mini(2, floori(phase * 3.1)) if phase < 0.96 else 3
	return int(data[0]) * group + int(clip[0]) + maxi(i, 0)

func draw_actor(canvas: CanvasItem, pos: Vector2, id: String, facing: Vector2,
		state: String, phase: float, weapon: String = "", tint: Color = Color.WHITE, species: String = "") -> void:
	var dir := octant(facing)
	var group := dir
	var regional := ""
	var sheet := "pilgrim"
	match state:
		"heavy", "swing", "cast": state = "attack"
		"parry", "block": state = "guard"
		"roll": state = "dodge"
		"moving": state = "walk"
	if id == "hero":
		if state in ["attack", "guard"]:
			sheet = page_for(weapon)
			group = kit_for(weapon, dir)
	elif id in Atlas.KINDS:
		sheet = "corrupted"
		if Species.INDEX.has(species):
			var selected: Array = Species.INDEX[species]
			regional = "region%d" % int(selected[0])
			group = 4 * int(selected[1]) + int([0, 1, 1, 2, 2, 2, 3, 3][dir])
		else:
			group += 8 * Atlas.KINDS.find(id)
	elif id in Atlas.DUELISTS and state in Atlas.CLIPS.duel[1]:
		sheet = "duel"
		group = 2 * Atlas.DUELISTS.find(id) + int(facing.x < 0)
	elif id in Atlas.STAFF:
		sheet = "staff"
		group += 8 * Atlas.STAFF.find(id)
	elif id in Atlas.GUESTS:
		sheet = "guests"
		group = Atlas.GUESTS.find(id)
	elif id in Atlas.PEOPLE:
		sheet = "haven"
		group += 8 * Atlas.PEOPLE.find(id)
		if state == "run":
			state = "walk"
	else:
		push_error("Unknown actor ID " + id)
		return
	if state not in Atlas.CLIPS[sheet][1]:
		state = "idle"
	if state != "jump":
		var shadow := INK_SHADOW
		shadow.a *= tint.a
		canvas.draw_rect(Rect2(pos - Vector2(10, 2), Vector2(22, 4)), shadow)
		canvas.draw_rect(Rect2(pos - Vector2(7, 3), Vector2(16, 6)), shadow)
	if id == "hero" and weapon in Atlas.WEAPONS and state in ["idle", "walk", "run", "jump"]:
		var page := page_for(weapon)
		var gear := _index(page, kit_for(weapon, dir), "carry", 0.0)
		_draw_cell(canvas, pos, page, gear, tint)
	_draw_cell(canvas, pos, regional if not regional.is_empty() else sheet, _index(sheet, group, state, phase), tint,id=="hero")
	if id=="hero" and pilgrim_style % Cloak.PINS.size() != 0 and state != "death":
		var height := 12 if state=="dodge" else 19
		Cloak.pin(canvas,pos+Vector2(4*signf(facing.x),-height),pilgrim_style,tint)

func _draw_cell(canvas: CanvasItem, pos: Vector2, sheet: String, cell: int, tint: Color, cloth: bool = false) -> void:
	var spec: Array = REGIONAL_CELL if sheet.begins_with("region") else Atlas.SHEETS[sheet]
	var size := Vector2(spec[0], spec[1])
	var anchor := Vector2(spec[3], spec[4])
	var uv := Vector2(cell % int(spec[2]), floori(cell / float(spec[2]))) * size
	var atlas := Cloak.fabric(sheet,pilgrim_style) if cloth and pilgrim_style>=Cloak.PINS.size() else _texture(sheet)
	if atlas == null:
		return
	canvas.draw_texture_rect_region(atlas, Rect2(pos - anchor, size), Rect2(uv, size), tint)
