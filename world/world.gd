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
var _owner: WeakRef

func configure(s: State) -> void:
	_owner = weakref(s)
	var layout: int = s.flags.get("world_generation",1)
	var market:bool=s.flags.get("northgate",false)==true and layout>=Terrain.DISTRICTS
	var life:bool = market and s.flags.get("northgate_life",false)==true
	var south:bool=market and s.flags.get("southbank",false)==true
	if atlas == null or atlas.seed_value != s.seed_value or atlas.generation != layout or atlas.northgate!=market or atlas.northgate_life!=life or atlas.southbank!=south:
		atlas = Terrain.new(s.seed_value,layout>=2,layout>=Terrain.SEEDED_SITES,layout>=Terrain.WILDS,layout>=Terrain.DISTRICTS)
		if market:atlas.add_northgate(life)
		if south:
			atlas.southbank=true
			preload("res://world/southbank.gd").lay_out(atlas)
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
	atlas.schedule(s.minute,s)

func sites() -> Array[Dictionary]:
	return shadow.anchors if shadow_active else atlas.anchors

func lookup(id: String) -> Dictionary:
	if not id.begins_with("wild:"):
		return _index.get(id, {})
	# Survey-only sites must never become interactables or warp anchors.
	if interior or shadow_active or not atlas or not atlas.frontier or not _owner:return {}
	var s: State = _owner.get_ref()
	if not s or s.mode!="field" or not s.visited.get(id,false):return {}
	var site := atlas.frontier.landmark(id)
	if site.is_empty():return {}
	var region := atlas.region_at(site.p)
	if region>s.unlocked:return {}
	# A later town layout may have paved over a formerly wild district.
	if absi(site.p.x)<250 and absi(site.p.y)<40 and atlas.tile(site.p).get("landmark_id")!=id:return {}
	site.merge({"id":id,"kind":"landmark","region":region})
	return site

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
