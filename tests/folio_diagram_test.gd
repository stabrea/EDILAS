extends SceneTree
const Game = preload("res://main.gd")
var app := Game.new()
var failures := 0
func check(ok: bool, name: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",name)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	app.testing = true
	root.add_child(app)
	await process_frame
	var data := {"title":"Shrine", "body":"Rules remain visible", "rows":[], "diagram":[{"label":"Stone", "value":"North", "active":true}, {"label":"Water", "value":"East", "active":false}, null, {"bad":1}]}
	app.folio.open_panel("root:diagram",data,2.0)
	await process_frame
	var flows := app.folio.find_children("Diagram","HFlowContainer",true,false)
	check(flows.size() == 1,"diagram rendered")
	if flows.size() == 1:
		check(flows[0].get_child_count() == 2,"valid cells only")
	app.folio.open_panel("root:empty",{"title":"Plain","rows":[]},1.0)
	await process_frame
	check(app.folio.find_children("Diagram","HFlowContainer",true,false).is_empty(),"no stale diagram")
	app.folio.close()
	await process_frame
	await process_frame
	await app.music.shutdown()
	app.free()
	await create_timer(.25).timeout
	print("Folio diagram failures ",failures)
	quit(1 if failures else 0)
