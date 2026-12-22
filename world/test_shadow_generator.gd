extends SceneTree
const ShadowField = preload("res://world/shadow_field.gd")
func _initialize() -> void:
	var failures := 0
	var checks := 0
	for seed: int in [0, 1, -1, 4242, 2147483647]:
		var a := ShadowField.new(seed)
		var b := ShadowField.new(seed)
		for x: int in range(-33,34):
			for y: int in range(-33,34):
				var p := Vector2i(x,y)
				var tile: Dictionary = a.tile(p)
				checks += 1
				if tile != b.tile(p): failures += 1
				if (absi(x) <= 1 or absi(y) <= 1) and absi(x) <= 32 and absi(y) <= 32 and tile.solid:
					failures += 1
				if p.length_squared() <= 36 and tile.solid: failures += 1
				if (absi(x) > 32 or absi(y) > 32) and not tile.solid: failures += 1
		for spawn: Vector2i in a.combat_spawns(Vector2i.ZERO):
			checks += 1
			if spawn.length_squared() <= 100 or a.tile(spawn).solid: failures += 1
	print("Shadow generator checks: %d, failures: %d" % [checks,failures])
	quit(0 if failures == 0 else 1)
