extends SceneTree

const Grid = preload("res://view/grid.gd")
const Entry = Grid.Entry

var checks: int = 0
var failed: int = 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		if failed < 5:
			push_error(label)

func _initialize() -> void:
	var grid := Grid.new()
	for viewport: Vector2 in [Vector2(1280, 720), Vector2(1280, 960), Vector2(1791, 765)]:
		for overhead: bool in [false, true]:
			for position: Vector2 in [Vector2.ZERO, Vector2(-16.1, 17.32), Vector2(65.7, -32.12)]:
				grid.frame(position, overhead, viewport)
				var coverage: Dictionary = {}
				for cell: Vector2i in grid.cells(grid.rect.grow(33)):
					check(not coverage.has(cell), "cell emitted twice")
					coverage[cell] = true
					var p := Vector2(cell) + Vector2(0.15, -0.345)
					var result := grid.unproject(grid.project(p))
					check(result.distance_to(p) < 0.001, "projection not invertible")
				for x in range(-36, 37):
					for y in range(-36, 37):
						var p := Vector2i(position.round()) + Vector2i(x, y)
						if grid.rect.grow(32).has_point(grid.raw(p)):
							check(coverage.has(p), "hole in ground at %s" % p)
				for axis: Vector2 in [Vector2.UP, Vector2.LEFT, Vector2(0.2, -1.0)]:
					var heading := grid.raw(grid.direction(axis)).normalized()
					check(heading.is_equal_approx(axis.normalized()), "bad direction")
	# One footprint and multiple layers neighboring a chunk boundary at x=16.
	var prop := Entry.new(Entry.Kind.PROP, Vector2(512, 256), Vector2i(16, 0), "tree", 0)
	var wall := Entry.new(Entry.Kind.STACK, Vector2(480, 240), Vector2i(15, 0), "wall", 0)
	var hero := Entry.new(Entry.Kind.HERO, Vector2(500, 245), Vector2i(15, 0), "hero", 0)
	var entries: Array[Grid.Entry] = [hero, prop, wall]
	for height: int in [0, 2, 22, 42]:
		wall.variant = height
		entries.sort_custom(Entry.before)
		check(entries == [wall, hero, prop], "chunk edge or elevated block lost sorting")
	hero.foot.y = 239.99
	entries.sort_custom(Entry.before)
	check(entries == [hero, wall, prop], "hero behind")
	hero.foot.y = 256.0
	entries.sort_custom(Entry.before)
	check(entries == [wall, prop, hero], "hero in front or tied")
	for n in 8:
		var direction := Vector2.RIGHT.rotated(TAU * n / 8)
		var alpha := Grid.opacity(direction * 30, 48, 80)
		if direction.y > 0.001:
			check(alpha < 0.35, "near foreground should fade")
		elif direction.y < -0.001:
			check(alpha > 0.99, "background should stay solid")
	check(Grid.opacity(Vector2(0, 90), 30, 40) > 0.99, "distant foreground")
	check(Grid.opacity(Vector2(55, 8), 30, 40) > 0.99, "lateral foreground")
	print("Projection / depth: %d checks, %d failures" % [checks, failed])
	quit(int(failed > 0))
