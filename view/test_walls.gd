extends SceneTree
## Compare foot collision and visible order independently at actual landmarks.
## Synthetic setup moves the observer to eight sides before a swept approach.
## No player save, scene load or mutation of the environment is needed.

const Session = preload("res://core/session.gd")
const Field = preload("res://view/field.gd")
const Grid = preload("res://view/grid.gd")
const Actors = preload("res://actors/actors.gd")
const Space = preload("res://combat/space.gd")

var game := Session.new()
var renderer := Field.new()
var checked := 0
var failures := 0
var hidden := 0
var blocked_approaches := 0
var covered: Dictionary = {}

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	checked += 1
	if not ok:
		failures += 1
		if failures <= 4:
			push_error(message)

func _run() -> void:
	root.add_child(renderer)
	game.begin(2,1927,1,null,false) # Eight approaches around a legacy 2D footprint.
	_check(bool(game.s.flags.get("ready", false)), "session did not initialize")
	renderer.bind(game.world, Actors.new(), game.combat, game.craft)
	var starts := var_to_bytes([game.s.bag, game.s.visited, game.s.xp, game.s.minute])
	for place: String in ["home", "tavern", "shop", "town0"]:
		var anchor := game.world.lookup(place)
		var origin := Vector2(anchor.p)
		for i in 8:
			var ray := Vector2.from_angle(PI * i / 4.0).round()
			var from := origin + ray * 2.0
			if not Space.fits(game.s, from):
				# Existing lampposts deliberately prevent some oblique
				# approaches. A rejected start is not a passed sweep.
				blocked_approaches += 1
				continue
			covered[i] = true
			for distance: float in [0.3, 0.85, 7.0]:
				var end: Vector2 = game.combat.move_safe(game.s, from, -ray * distance)
				var delta := end - origin
				var normal := (delta * ray).abs()
				_check(Space.fits(game.s, end), "hitbox entered " + place)
				_check(maxf(normal.x, normal.y) >= 1.725 - 0.0001, "collision footprint crossed")
				# A diagonal can slide along one facade and continue around
				# the corner. Trace every actual swept step instead of using
				# the final side of the building to infer a crossing.
				var count := ceili(distance / 0.135)
				var here := from
				for n in count:
					here = game.combat.move_safe(game.s, here, -ray * distance / count)
					_check(Space.fits(game.s, here), "inside " + place)
				_check(here.distance_to(end) < 0.001, "substep mismatch at " + place)
				if ray.x == 0.0 or ray.y == 0.0:
					_check(delta.dot(ray) > 0.0, "passed through " + place)
			game.s.pos = game.combat.move_safe(game.s, from, -ray * 0.85)
			renderer.refresh(game.s, anchor, "", Vector2i.ZERO, true, true)
			await process_frame
			await process_frame
			var person := -1
			var building := -1
			var row := 0
			for entry: Grid.Entry in renderer._visible_rows:
				if entry.kind == Grid.Entry.Kind.HERO:
					person = row
				if entry.kind == Grid.Entry.Kind.PROP and entry.cell == anchor.p:
					building = row
				row += 1
			_check(person >= 0 and building >= 0, "absent actor or " + place)
			var diff := (renderer.project(origin) - renderer.project(game.s.pos)) / Grid.ZOOM
			_check((person < building) == (diff.y > 0.0), "wrong side of " + place)
			if diff.y > 0.0 and absf(diff.x) <= 84.0:
				hidden += 1
				_check(renderer._cut(renderer.project(origin) / Grid.ZOOM, 84, 112) < 0.35, "no cutaway")
	_check(covered.size() == 8 and hidden > 0, "missing approach direction or occlusion")
	_check(starts == var_to_bytes([game.s.bag, game.s.visited, game.s.xp, game.s.minute]), "rendering had gameplay side effects")
	print("Building approaches: %d directions collectively, %d occupied starts omitted, %d cutaways. %d checks, %d failures" %
			[covered.size(), blocked_approaches, hidden, checked, failures])
	quit(int(failures > 0))
