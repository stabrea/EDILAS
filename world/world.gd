extends RefCounted

const State = preload("res://core/state.gd")
const Terrain = preload("res://world/terrain.gd")
const ShadowField = preload("res://world/shadow_field.gd")
const Strata = preload("res://world/strata.gd")
const Rooms = preload("res://world/rooms.gd")
const DEPTHS := [5, 3, 3, 3, 3, 3, 6, 5, 3, 3, 4, 4, 5]
var anchors: Array[Dictionary] = []
var atlas: Terrain
var shadow: ShadowField
var shadow_active := false
var interior: Rooms
var _index: Dictionary = {}

func configure(s: State) -> void:
	var layout: int = s.flags.get("world_generation",1)
	if atlas == null or atlas.seed_value != s.seed_value or atlas.generation != layout:
		atlas = Terrain.new(s.seed_value,layout>=2,layout>=Terrain.SEEDED_SITES,layout>=Terrain.WILDS,layout>=Terrain.DISTRICTS)
	shadow_active = s.mode == "shadow_field"
	if shadow == null or shadow.seed_value != s.seed_value:
		shadow = ShadowField.new(s.seed_value)
	schedule(s)
	if s.mode == "dungeon" and s.place == "strata" and s.floor_no >= 6 and s.floor_no <= 120:
		interior = Strata.new(s)
	else:
		interior = Rooms.new(s) if s.mode in ["room", "dungeon"] else null
	anchors = interior.anchors if interior else shadow.anchors if shadow_active else atlas.anchors
	_index.clear()
	for anchor: Dictionary in anchors:
		_index[anchor.id] = anchor

func schedule(s: State) -> void:
	atlas.schedule(s.minute)

func sites() -> Array[Dictionary]:
	return shadow.anchors if shadow_active else atlas.anchors

func lookup(id: String) -> Dictionary:
	return _index.get(id, {})

func spawn() -> Vector2:
	return interior.start if interior else Vector2(0,2) if shadow_active else Vector2.ZERO

func tile(p: Vector2i) -> Dictionary:
	return interior.cells.get(p, interior.wall) if interior else shadow.tile(p) if shadow_active else atlas.tile(p)

func terrain(p: Vector2i) -> Dictionary:
	return shadow.terrain(p) if shadow_active else atlas.terrain(p)

func region_at(p: Vector2i) -> int:
	return shadow.region_at(p) if shadow_active else atlas.region_at(p)

func combat_spawns(near: Vector2i) -> Array[Vector2i]:
	return interior.hostiles if interior else shadow.combat_spawns(near) if shadow_active else atlas.combat_spawns(near)

func floor_count(region: int) -> int:
	return DEPTHS[region]

static func strata_region(floor_no: int) -> int:
	return clampi(1 + floori((floor_no - 1) / 25.0),1,5)

static func strata_name(floor_no: int) -> String:
	return ["Briar Galleries", "Kiln Line", "The Saltworks", "Chalk Ossuary",
		"Star Below"][strata_region(floor_no)-1]

static func strata_text(floor_no: int) -> String:
	return Strata.passage(floor_no)

func floors(place: String) -> int:
	if place == "strata":
		return 120
	if place == "rift":
		return 3
	if place == "shadow":
		return 4
	var suffix := place.trim_prefix("dungeon")
	var idx := int(suffix)
	if place.begins_with("dungeon") and suffix.is_valid_int() and idx >= 0 and idx < DEPTHS.size():
		return DEPTHS[idx]
	return 1
