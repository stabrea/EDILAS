extends SceneTree
## Verify projection and the separation of surface construction and workers.
const Field = preload("res://view/field.gd")
const State = preload("res://core/state.gd")
const Grid = preload("res://view/grid.gd")

class FixtureWorld extends RefCounted:
	var anchors: Array[Dictionary] = []
	func tile(p: Vector2i) -> Dictionary:
		return {"ground":"wall" if p.x >= 8 else "stone", "region":0,
				"object":"", "solid":p.x >= 8, "protected":false}

class FixtureCraft extends RefCounted:
	func layer(_id: String) -> int:
		return 0

class FixtureActors extends RefCounted:
	func draw_actor(_c: CanvasItem, _p: Vector2, _id: String, _facing: Vector2,
			_pose: String, _phase: float, _weapon: String, _tint: Color, _species: String) -> void:
		pass

class FixtureCombat extends RefCounted:
	func render_fx(_c: CanvasItem, _s: State, _project: Callable) -> void:
		pass

var failures := 0
func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var field := Field.new()
	root.add_child(field)
	field.bind(FixtureWorld.new(), FixtureActors.new(), FixtureCombat.new(), FixtureCraft.new())
	var s := State.new()
	s.pos = Vector2.ZERO
	s.blocks[Vector2i.ZERO] = ["flag"]
	s.social["sites"] = {Vector2i.ZERO:{"workers":{"Rowan":"wood"}}}
	s.mode = "shadow_field"
	field.refresh(s, {}, "", Vector2i.ZERO, true, true)
	field._collect()
	check(field._grid.iso, "Shadow field should use isometric projection")
	check(field.unproject(field.project(Vector2(2.25, -3.5))).distance_to(Vector2(2.25, -3.5)) < 0.001, "Shadow picking")
	check(field._visible_rows.filter(func(e): return e.kind == Grid.Entry.Kind.STACK).is_empty(), "Surface block leaked into shadow field")
	check(field._visible_rows.filter(func(e): return e.kind == Grid.Entry.Kind.NPC).is_empty(), "Surface worker leaked into shadow field")
	check(field._ground.cells[Vector2i(8, 0)].id == "wall", "Shadow boundary fixture")
	check(field._air.sun == Color("c9b5e3"), "Shadow lighting")
	s.mode = "field"
	field.refresh(s, {}, "", Vector2i.ZERO, true, true)
	field._collect()
	check(field._grid.iso, "Surface projection changed")
	check(not field._visible_rows.filter(func(e): return e.kind == Grid.Entry.Kind.STACK).is_empty(), "Surface block missing")
	check(not field._visible_rows.filter(func(e): return e.kind == Grid.Entry.Kind.NPC).is_empty(), "Surface worker missing")
	s.mode = "room"
	field.refresh(s, {}, "", Vector2i.ZERO, true, true)
	field._collect()
	check(not field._grid.iso, "Room projection changed")
	await process_frame
	await process_frame
	check(field._art._missing.is_empty(), "Missing shadow or surface atlas frame")
	print("Shadow view fixtures: %d failures" % failures)
	quit(int(failures > 0))
