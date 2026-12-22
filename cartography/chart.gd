extends RefCounted
## A survey is local to one open atlas. Tiles are clipped to sight and prior exploration.
## Texture generation never enters the simulation, streaming or discovery code.

const State = preload("res://core/state.gd")
const World = preload("res://world/world.gd")
const Nodes = preload("res://journey/nodes.gd")
const INK := Color("0b1928")
const GOLD := Color("f1c57c")
const MINT := Color("98e4ce")
const RED := Color("ffa080")
const TERRAIN: Array[Color] = [
	Color("376552"), Color("4f5f45"), Color("884e3f"), Color("26717c"),
	Color("85765b"), Color("564672"), Color("8a8851")
]
const STAMP := 8
const CHUNK := 4
# The survey owns 4 × 4 cells. Pack four by four surveys in a single texture
# to bound texture changes while zoomed out on a long pilgrimage.
const PAGE := CHUNK * 4
const SIDE := PAGE * STAMP
const BRUSH := 8
const BAKE_BUDGET_US := 4500
const KEEP_PAGES := 256
var pending := false
var coverage: Dictionary[Vector2i, float] = {}
var chunks: Dictionary[Vector2i, bool] = {}
var textures: Dictionary[Vector2i, Texture2D] = {}
var _pages: Dictionary[Vector2i, bool] = {}
var _state: State
var _world: World
var _cache_key: Array = []
var _owner: WeakRef
var _universe: WeakRef

func detach() -> void:
	# Drop the live session on close. Retaining at most 16 small pages makes
	# it cheap to consult the same survey again while choosing a route.
	_state = null
	_world = null
	pending = false
	# Keep the compact survey index and immutable input snapshot even for a
	# long journey. GPU page textures remain capped separately on dismissal.
	if _cache_key.is_empty():
		_forget()
	elif textures.size() > 16:
		textures.clear()

func _forget() -> void:
	_cache_key = []
	_owner = null
	_universe = null
	coverage.clear()
	chunks.clear()
	textures.clear()
	_pages.clear()

func _field() -> bool:
	return _state.mode in ["field", "shadow_field"]

func _visited() -> Dictionary:
	if _state.mode == "shadow_field":
		var beyond: Dictionary = _state.flags.get("beyond", {})
		var shadow: Dictionary = beyond.get("shadow_world", {})
		return shadow.get("visited", {})
	return _state.visited

func _depleted() -> Dictionary:
	if _state.mode == "shadow_field":
		var beyond: Dictionary = _state.flags.get("beyond", {})
		var shadow: Dictionary = beyond.get("shadow_world", {})
		return shadow.get("depleted", {})
	return _state.depleted

func survey(s: State, world: World) -> void:
	_state = s
	_world = world
	pending = false
	var key: Array = []
	var discovered: Dictionary = _visited()
	if _field():
		# Compare the complete contents against owned snapshots, not dictionary
		# size or a collision-prone hash. Live values may change in place.
		key = [s.get_instance_id(), world.get_instance_id(), s.seed_value, s.mode,
			s.day, s.region, s.unlocked, s.pos.round(), discovered,
			s.blocks if s.mode == "field" else {}, _depleted()]
		if _owner != null and _universe != null and _owner.get_ref() == s and _universe.get_ref() == world and key == _cache_key:
			return
	_forget()
	_cache_key = key.duplicate(true)
	if not key.is_empty():
		_owner = weakref(s)
		_universe = weakref(world)
	if _field():
		for location: Variant in discovered:
			if location is Vector2i and discovered[location]:
				chunks[location] = true
		var here := Vector2i(s.pos.round())
		for x: int in range(-BRUSH, BRUSH + 1):
			for y: int in range(-BRUSH, BRUSH + 1):
				var off := Vector2i(x, y)
				if off.length_squared() <= BRUSH * BRUSH:
					_record(here + off, clampf((BRUSH + 0.5 - off.length()) / 2.7, 0.0, 1.0))
	else:
		# Use the actual set of open cells. Side chambers can be far from a door.
		var bounds := Rect2i(Vector2i(s.pos.round()), Vector2i.ONE)
		for cell: Vector2i in world.interior.cells:
			bounds = bounds.expand(cell)
		bounds = bounds.grow(1)
		for x: int in range(bounds.position.x, bounds.end.x):
			for y: int in range(bounds.position.y, bounds.end.y):
				var p := Vector2i(x, y)
				var tile := world.tile(p)
				if tile.ground not in ["wall", "void"] or tile.get("object", "") != "":
					_record(p, 1.0)
					for v: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
						_record(p + v, 0.63)

	for chunk: Vector2i in chunks:
		# Index only pages touched by the survey. A two-cell penumbra can
		# cross a page edge on either axis, including west of the origin.
		var page := Vector2i(chunk.x >> 2, chunk.y >> 2)
		_pages[page] = true
		if _field():
			var x := -1 if (chunk.x & 3) == 0 else (1 if (chunk.x & 3) == 3 else 0)
			var y := -1 if (chunk.y & 3) == 0 else (1 if (chunk.y & 3) == 3 else 0)
			if x != 0:
				_pages[page + Vector2i(x, 0)] = true
			if y != 0:
				_pages[page + Vector2i(0, y)] = true
			if x != 0 and y != 0:
				_pages[page + Vector2i(x, y)] = true

func strength_at(p: Vector2i) -> float:
	var near: float = coverage.get(p, 0.0)
	if not _field() or near >= 1.0:
		return near
	var discovered := _visited()
	var chunk := Vector2i(p.x >> 2, p.y >> 2)
	if bool(discovered.get(chunk, false)):
		return 1.0
	# Evaluate fog per visible tile instead of expanding the entire explored
	# world into a second dictionary every time the player opens the map.
	var x := p.x & 3
	var y := p.y & 3
	var dx := x + 1 if x < 2 else x - 4
	var dy := y + 1 if y < 2 else y - 4
	var sx := Vector2i(-signi(dx), 0)
	var sy := Vector2i(0, -signi(dy))
	if bool(discovered.get(chunk + sx, false)):
		near = maxf(near, 1.4 - absf(dx) * 0.48)
	if bool(discovered.get(chunk + sy, false)):
		near = maxf(near, 1.4 - absf(dy) * 0.48)
	if bool(discovered.get(chunk + sx + sy, false)):
		near = maxf(near, 1.4 - Vector2(dx, dy).length() * 0.48)
	return near

func _record(p: Vector2i, value: float) -> void:
	if coverage.get(p, 0.0) >= value:
		return
	coverage[p] = value
	chunks[Vector2i(floori(float(p.x) / CHUNK), floori(float(p.y) / CHUNK))] = true

func _stamp(img: Image, cell: Vector2i, origin: Vector2i) -> void:
	var strength := strength_at(cell)
	if strength <= 0.0:
		return
	var field := _field()
	var surface := _state.mode == "field"
	if _state.mode == "shadow_field" and (absi(cell.x) > 32 or absi(cell.y) > 32):
		return
	var t := _world.terrain(cell) if surface else _world.tile(cell)
	var land: int = clampi(t.get("region", _state.region), 0, TERRAIN.size() - 1)
	if surface and land > _state.unlocked:
		return
	var ground: String = t.ground
	var prop: String = t.get("object", "")
	var depleted := int(_depleted().get(Nodes.key(_state, cell), 0)) > _state.day if field else false
	if depleted:
		prop = ""
	var noise := absi(hash(cell))
	var base := TERRAIN[land]
	if ground == "road":
		base = Color("b79462")
	elif ground == "water":
		base = Color("195572")
	elif ground in ["wall", "void"]:
		base = Color("273447")
	elif ground == "hazard":
		base = Color("993e52")
	elif ground == "stone":
		base = Color("455365").lerp(base, 0.21)
	elif not field:
		base = Color("76553e") if _state.mode == "room" else Color("536977")
	var shade := (noise % 12) * 0.008
	base = base.darkened(shade)
	var edge := base.darkened(0.08)
	var ink := INK.lerp(base, strength)
	img.fill_rect(Rect2i(origin, Vector2i(STAMP, STAMP)), INK.lerp(edge, strength))
	img.fill_rect(Rect2i(origin, Vector2i(STAMP - 1, STAMP - 1)), ink)
	var tint := INK.lerp(base.lightened(0.23), strength)
	var deep := INK.lerp(base.darkened(0.35), strength)
	img.set_pixelv(origin + Vector2i(noise % 6 + 1, (noise / 67) % 6 + 1), tint)
	if ground == "water":
		_raster(img, origin, ["        ", "        ", "  ++    ", "    ++  ", "        ", " ++  ++ "], tint, deep)
	elif ground == "hazard":
		_raster(img, origin, ["       ", "     + ", "    +  ", "   + ++", "  + ++ ", " + ++  "], RED.lerp(ink, 0.5), deep)
	elif ground == "road":
		_raster(img, origin, ["   --  ", "    +  ", " +    +", "       ", "   +   ", "   -   "], tint, INK.lerp(base.darkened(0.22), strength))
	elif prop in ["tree", "mushroom", "bush"]:
		_raster(img, origin, ["   -   ", "  -+-  ", "  +--  ", " -+--- ", "  ---  ", " -+--- ", "   -  "], tint, INK.lerp(Color("182f31"), strength))
	elif prop in ["ore", "rock"]:
		_raster(img, origin, ["       ", "  ++   ", " +--++ ", " ----+ ", " ----- "], Color("a1b3bb").lerp(ink, 0.44), deep)
	elif t.get("solid", false) and ground != "wall" and not depleted:
		img.fill_rect(Rect2i(origin + Vector2i.ONE, Vector2i(6, 6)), deep)
	if surface and _state.blocks.has(cell):
		_raster(img, origin, ["        ", "  +++++ ", " ++++++ ", " +----+ ", " +----+ ", " +----+ ", " ++++++ "], Color("dfa96d"), deep)

func _raster(img: Image, origin: Vector2i, pixels: Array, light: Color, dark: Color) -> void:
	for row: int in pixels.size():
		var pattern: String = pixels[row]
		for column: int in pattern.length():
			if pattern[column] != " ":
				img.set_pixelv(origin + Vector2i(column, row), light if pattern[column] == "+" else dark)

func _texture(page: Vector2i) -> Texture2D:
	if not textures.has(page):
		var img := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
		img.fill(Color.TRANSPARENT)
		for x: int in PAGE:
			for y: int in PAGE:
				var cell := Vector2i(x, y)
				_stamp(img, PAGE * page + cell, STAMP * cell)
		textures[page] = ImageTexture.create_from_image(img)
	return textures[page]

func paint(c: CanvasItem, transform: Transform2D, bounds: Rect2) -> void:
	var start := Time.get_ticks_usec()
	pending = false
	c.draw_set_transform_matrix(transform)
	for key: Vector2i in _pages:
		var origin := Vector2(key * PAGE) - Vector2(0.5, 0.5)
		var region := Rect2(origin, Vector2(PAGE, PAGE))
		if bounds.intersects(transform * region):
			if not textures.has(key) and Time.get_ticks_usec() - start >= BAKE_BUDGET_US:
				pending = true
				continue
			c.draw_texture_rect(_texture(key), region, false)
		elif textures.size() > KEEP_PAGES:
			textures.erase(key)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
