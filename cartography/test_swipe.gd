extends SceneTree
const Map = preload("res://cartography/map.gd")
const State = preload("res://core/state.gd")
const World = preload("res://world/world.gd")
var failed := 0
func check(ok: bool, msg: String) -> void:
	if not ok:
		failed += 1
		printerr("MAP SWIPE FAIL ",msg)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var state := State.new()
	var world := World.new()
	world.configure(state)
	for i: int in 16:
		world.anchors.append({"id":"test%d" % i,"name":"Test Town %d" % i,"kind":"town","region":0,"p":Vector2i(i+5,0)})
	var map := Map.new()
	root.add_child(map)
	await process_frame
	map.open_map(state,world,"home","Find the hearth",2.0)
	for i: int in 12: await process_frame
	var target: Button
	for node: Node in map._columns.get_children():
		if node is Button and node.text.begins_with("Test Town"):
			target = node
			break
	if target == null:
		printerr("MAP SWIPE FAIL no fixture row")
		quit(1)
		return
	map._side.ensure_control_visible(target)
	for i: int in 6: await process_frame
	var start := target.get_global_rect().get_center()
	var before: int = map._side.scroll_vertical
	var selected: String = str(map._selected.get("id",""))
	var down := InputEventScreenTouch.new()
	down.index = 0
	down.position = start
	down.pressed = true
	root.push_input(down,true)
	await process_frame
	for i: int in 10:
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = start + Vector2(0,-12*(i+1))
		drag.relative = Vector2(0,-12)
		drag.screen_relative = drag.relative
		root.push_input(drag,true)
		await process_frame
	var up := InputEventScreenTouch.new()
	up.index = 0
	up.position = start + Vector2(0,-120)
	up.pressed = false
	root.push_input(up,true)
	for i: int in 4: await process_frame
	check(map._side.scroll_vertical > before,"swipe starting on site moves the list")
	check(str(map._selected.get("id","")) == selected,"swipe does not select a site")
	map.queue_free()
	await process_frame
	print("Map swipe failures ",failed)
	quit(1 if failed else 0)
