extends SceneTree
## Chart isolation, shadow sites, and surface regression checks.
const State = preload("res://core/state.gd")
const World = preload("res://world/world.gd")
const Chart = preload("res://cartography/chart.gd")
const Map = preload("res://cartography/map.gd")
var failures: Array[String] = []

func check(result: bool, label: String) -> void:
	if not result:
		failures.append(label)
		printerr("FAIL ", label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var s := State.new()
	s.mode = "shadow_field"
	s.region = 5
	s.unlocked = 0
	s.visited = {Vector2i(7, 0): true, "town0": true}
	s.blocks = {Vector2i.ZERO: ["flag"]}
	s.flags = {"pin":"town0", "beyond":{"shadow_world":{"visited":{Vector2i(5, 0):true, "shadow_cache_east":true}}}}
	var world := World.new()
	world.configure(s)
	var chart := Chart.new()
	chart.survey(s, world)
	check(chart.strength_at(Vector2i(20, 0)) == 1.0, "shadow discovery visible")
	check(chart.strength_at(Vector2i(28, 0)) == 0.0, "surface discovery isolated")
	var img := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	chart._stamp(img, Vector2i.ZERO, Vector2i.ZERO)
	var with_surface_blocks := img.get_data()
	check(img.get_pixel(0, 0).a > 0.0, "shadow terrain visible despite surface unlock")
	s.blocks.clear()
	img.fill(Color.TRANSPARENT)
	chart._stamp(img, Vector2i.ZERO, Vector2i.ZERO)
	check(img.get_data() == with_surface_blocks, "surface blocks absent from shadow chart")
	img.fill(Color.TRANSPARENT)
	chart._stamp(img, Vector2i(33, 0), Vector2i.ZERO)
	check(img.get_pixel(0, 0).a == 0.0, "finite shadow bounds")
	s.blocks = {Vector2i.ZERO: ["flag"]}
	var map := Map.new()
	root.add_child(map)
	await process_frame
	map.open_map(s, world, "town0", "surface objective", 1.0)
	check(map._screen_name == "Shadow World", "shadow map title")
	check(map._pin() == "" and not map._can_travel(), "surface pin and travel unavailable")
	check(map._target == "" and not map._objective.contains("surface"), "surface objective hidden")
	check(map._sites.any(func(a: Dictionary) -> bool: return a.id == "shadow_cache_east"), "discovered shadow site visible")
	check(not map._sites.any(func(a: Dictionary) -> bool: return a.id == "town0" or a.kind == "flag"), "surface sites and flags absent")
	map.hide()
	s.mode = "field"
	s.region = 0
	world.configure(s)
	chart.survey(s, world)
	check(chart.strength_at(Vector2i(28, 0)) == 1.0, "surface discovery preserved")
	check(chart.strength_at(Vector2i(20, 0)) == 0.0, "shadow discovery excluded on surface")
	map.open_map(s, world, "town0", "surface objective", 1.0)
	check(map._pin() == "town0" and map._target == "town0", "surface map pin and target preserved")
	map.hide()
	for mode: String in ["room", "dungeon"]:
		s.mode = mode
		s.place = "tavern" if mode == "room" else "dungeon0"
		world.configure(s)
		chart.survey(s, world)
		check(not chart.chunks.is_empty(), mode + " chart still has interior")
		map.open_map(s, world, "", "", 1.0)
		check(not map._field() and map._basis().x.y == 0.0, mode + " map remains top-down")
		map.hide()
	map.queue_free()
	await process_frame
	if failures.is_empty():
		print("PASS shadow chart isolation and surface regression")
		quit(0)
	else:
		printerr("FAILED ", failures.size(), " checks")
		quit(1)
