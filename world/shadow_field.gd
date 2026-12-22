extends RefCounted
## A finite reflection, generated deterministically from the campaign seed.
## Clear roads connect each cache and the return gate on every seed.
const LIMIT := 32
const SIDE := 16
const CACHE_LIMIT := 36
var seed_value: int
var anchors: Array[Dictionary] = []
var chunks: Dictionary = {}

func _init(seed: int) -> void:
	seed_value = seed
	anchors = [
		{"id":"shadow_exit", "kind":"exit", "art":"exit", "p":Vector2i(0,0), "region":5, "name":"Return to the Void"},
		{"id":"shadow_cache_east", "kind":"treasure", "art":"treasure", "p":Vector2i(20,0), "region":5, "name":"The Drowned Reflection"},
		{"id":"shadow_cache_west", "kind":"treasure", "art":"treasure", "p":Vector2i(-20,0), "region":5, "name":"The Silent Orchard"},
		{"id":"shadow_cache_north", "kind":"treasure", "art":"treasure", "p":Vector2i(0,-20), "region":5, "name":"The Unlit Watch"},
		{"id":"shadow_cache_south", "kind":"treasure", "art":"treasure", "p":Vector2i(0,20), "region":5, "name":"The Hollow Table"}
	]

func schedule(_minute: int) -> void:
	pass

func region_at(_p: Vector2i) -> int:
	return 5

func _hash(p: Vector2i, salt: int = 0) -> int:
	var h := (seed_value ^ (p.x * 73856093) ^ (p.y * 19349663) ^ salt) & 0x7fffffff
	h = (((h >> 16) ^ h) * 0x45d9f3b) & 0x7fffffff
	h = (((h >> 16) ^ h) * 0x45d9f3b) & 0x7fffffff
	return h ^ (h >> 16)

func terrain(p: Vector2i) -> Dictionary:
	if absi(p.x) > LIMIT or absi(p.y) > LIMIT:
		return {"region":5, "ground":"wall", "object":"", "solid":true, "protected":true}
	# The cross is kept open and links the four landmarks and the gate.
	var path := absi(p.x) <= 1 or absi(p.y) <= 1
	var arrival := p.length_squared() <= 36
	var n := _hash(p) % 1000
	var ground := "road" if path else ("hazard" if n < 48 and not arrival else "stone")
	var obj := ""
	if not path and not arrival and ground != "hazard":
		if n < 145: obj = "ore"
		elif n < 205: obj = "mushroom"
		elif n < 235: obj = "herb"
	return {"region":5, "ground":ground, "object":obj,
		"solid":ground == "hazard" or obj == "ore", "protected":arrival}

func tile(p: Vector2i) -> Dictionary:
	var chunk := Vector2i(p.x >> 4,p.y >> 4)
	var cells: Array = chunks.get(chunk,[])
	if cells.is_empty():
		if chunks.size() >= CACHE_LIMIT:
			chunks.erase(chunks.keys()[0])
		for y: int in SIDE:
			for x: int in SIDE:
				cells.append(terrain(chunk * SIDE + Vector2i(x,y)))
		chunks[chunk] = cells
	return cells[(p.y & 15) * SIDE + (p.x & 15)]

func combat_spawns(near: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var center := Vector2i(near.x >> 3, near.y >> 3)
	for y: int in range(-2,3):
		for x: int in range(-2,3):
			var c := center + Vector2i(x,y)
			var roll := _hash(c, 727)
			var p := c * 8 + Vector2i(2 + roll % 5,2 + (roll >> 5) % 5)
			if p.length_squared() > 100 and absi(p.x) < LIMIT and absi(p.y) < LIMIT and not terrain(p).solid:
				result.append(p)
	return result
