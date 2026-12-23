extends SceneTree

const Land = preload("res://world/terrain.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func _initialize() -> void:
	for version: int in range(1, 5):
		var map := Land.new(1927, version>=2, version>=3, version>=4)
		var source := Land.new(1927, version>=2, version>=3, version>=4)
		var pos := Vector2i(-1,-17)
		var first := map.tile(pos)
		check(map.chunks.size()==1 and map.chunks[Vector2i(-1,-2)].count(null)==255, "a border probe generates one cell")
		check(is_same(first,map.tile(pos)) and first.is_read_only(), "immutable reuse")
		for x: int in range(-54, 36):
			for y: int in [17,-17,0,-16,1,15,-1,16,-15]:
				var p := Vector2i(x,y)
				check(map.tile(p)==source.terrain(p),"generation %d at %s" % [version,p])
		for n: int in Land.CACHE_LIMIT+1:
			var p := Vector2i(16*n,300)
			check(map.tile(p)==source.terrain(p),"distant probes")
		check(map.chunks.size()==Land.CACHE_LIMIT and not map.chunks.has(Vector2i(-1,-2)), "bounded cache")
		check(map.tile(pos)==first, "stable after eviction")
	print("Lazy terrain ", checks, " checks, ",failures," failures")
	quit(1 if failures else 0)
