extends SceneTree
## Disposable in-memory cache correctness and timing fixture.
const State = preload("res://core/state.gd")
const World = preload("res://world/world.gd")
const Chart = preload("res://cartography/chart.gd")
const Nodes = preload("res://journey/nodes.gd")
var failures := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", message)

func parity(c: RefCounted, s: RefCounted, w: RefCounted, message: String) -> void:
	var fresh := Chart.new()
	fresh.survey(s, w)
	check(c.chunks == fresh.chunks and c.coverage == fresh.coverage and c._pages == fresh._pages, message + " indexes")
	for p: Vector2i in [Vector2i.ZERO, Vector2i(19, 12), Vector2i(-20, -20), Vector2i(10000, 20)]:
		check(is_equal_approx(c.strength_at(p), fresh.strength_at(p)), message + " visibility")
	# Compare exact baked map pixels, including previously cached textures.
	check(c._texture(Vector2i.ZERO).get_image().get_data() == fresh._texture(Vector2i.ZERO).get_image().get_data(), message + " pixels")

func _initialize() -> void:
	var s := State.new()
	var w := World.new()
	w.configure(s)
	for i: int in 50000:
		s.visited[Vector2i(i % 250 - 125, i / 250 - 100)] = true
	var c := Chart.new()
	c.survey(s, w)
	check(not c._cache_key.is_empty(), "large survey cache enabled")
	var times: Array[int] = []
	for i: int in 10:
		c.detach()
		var start := Time.get_ticks_usec()
		c.survey(s, w)
		times.append(Time.get_ticks_usec() - start)
	times.sort()
	print("CACHE_TIMING median_us=%d p95_us=%d samples=%s" % [times[5], times[9], times])
	parity(c, s, w, "unchanged")
	for i: int in 17:
		c.textures[Vector2i(i, 10000)] = ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
	c.detach()
	check(c.textures.is_empty() and not c.chunks.is_empty(), "large texture set released without losing index")
	c.survey(s, w)
	parity(c, s, w, "after texture eviction")
	s.visited.erase(Vector2i(-125, -100))
	s.visited[Vector2i(10000, 5)] = true
	c.detach()
	c.survey(s, w)
	parity(c, s, w, "same-size discovery change")
	s.visited[Vector2i(10001, 5)] = true
	c.detach()
	c.survey(s, w)
	parity(c, s, w, "added discovery")
	s.blocks[Vector2i.ZERO] = ["floor"]
	c.detach()
	c.survey(s, w)
	var key_before: Array = c._cache_key.duplicate(true)
	s.blocks[Vector2i.ZERO][0] = "wall"
	c.detach()
	c.survey(s, w)
	check(c._cache_key != key_before, "same-size nested construction invalidates")
	parity(c, s, w, "construction")
	s.depleted[Vector2i(2, 2)] = 2
	c.detach()
	c.survey(s, w)
	key_before = c._cache_key.duplicate(true)
	s.depleted[Vector2i(2, 2)] = 3
	c.detach()
	c.survey(s, w)
	check(c._cache_key != key_before, "same-size depletion invalidates")
	for change: String in ["day", "position", "unlock"]:
		key_before = c._cache_key.duplicate(true)
		match change:
			"day": s.day += 1
			"position": s.pos += Vector2(3, 0)
			"unlock": s.unlocked += 1
		c.detach()
		c.survey(s, w)
		check(c._cache_key != key_before, change + " invalidates")
		parity(c, s, w, change)
	var replacement := State.new()
	replacement.visited = s.visited.duplicate(true)
	var w2 := World.new()
	w2.configure(replacement)
	key_before = c._cache_key.duplicate(true)
	c.detach()
	c.survey(replacement, w2)
	check(c._cache_key != key_before, "restored state invalidates")
	parity(c, replacement, w2, "restore")
	replacement.mode = "shadow_field"
	replacement.flags = {"beyond":{"shadow_world":{"visited":{Vector2i(5, 0): true}}}}
	w2.configure(replacement)
	c.detach()
	c.survey(replacement, w2)
	parity(c, replacement, w2, "shadow realm")
	# Bake an actual shadow ore, then change an existing claim value without
	# changing dictionary size. Reopening must redraw it and regrow at dawn.
	var ore := Vector2i(-1, -1)
	for x: int in range(2, 16):
		for y: int in range(2, 16):
			if w2.tile(Vector2i(x, y)).get("object", "") == "ore":
				ore = Vector2i(x, y)
				break
		if ore.x >= 0:
			break
	check(ore.x >= 0, "fixture finds a shadow ore")
	replacement.flags.beyond.shadow_world.visited[Vector2i(ore.x >> 2, ore.y >> 2)] = true
	var node_key: Variant = Nodes.key(replacement, ore)
	replacement.flags.beyond.shadow_world.depleted = {node_key: replacement.day}
	c.detach()
	c.survey(replacement, w2)
	var intact := c._texture(Vector2i.ZERO).get_image().get_data()
	replacement.flags.beyond.shadow_world.depleted[node_key] = replacement.day + 2
	c.detach()
	c.survey(replacement, w2)
	var depleted := c._texture(Vector2i.ZERO).get_image().get_data()
	check(depleted != intact, "shadow same-size depletion redraws ore")
	parity(c, replacement, w2, "shadow depleted")
	replacement.day += 2
	c.detach()
	c.survey(replacement, w2)
	check(c._texture(Vector2i.ZERO).get_image().get_data() == intact, "shadow ore regrows on due day")
	parity(c, replacement, w2, "shadow regrowth")
	replacement.flags.beyond.shadow_world.visited.erase(Vector2i(5, 0))
	replacement.flags.beyond.shadow_world.visited[Vector2i(6, 0)] = true
	c.detach()
	c.survey(replacement, w2)
	parity(c, replacement, w2, "shadow same-size discovery change")
	replacement.mode = "field"
	w2.configure(replacement)
	c.detach()
	c.survey(replacement, w2)
	parity(c, replacement, w2, "return to surface")
	# A false archive entry is explicitly not surveyed, including its fog edge.
	var false_chunk := Vector2i(1000, 1000)
	replacement.visited[false_chunk] = false
	c.detach()
	c.survey(replacement, w2)
	check(c.strength_at(false_chunk * 4) == 0.0, "false discovery stays hidden")
	check(c.strength_at(false_chunk * 4 + Vector2i(-1, 0)) == 0.0, "false discovery has no fog edge")
	replacement.visited[false_chunk] = true
	c.detach()
	c.survey(replacement, w2)
	check(c.strength_at(false_chunk * 4) == 1.0, "same-size true discovery revealed")
	print("Cache test %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
