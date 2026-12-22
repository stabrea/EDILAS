extends SceneTree
const Game = preload("res://main.gd")
var g := Game.new()
var failures := 0
var checks := 0
func check(ok: bool, name: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL HUD ", name)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	g.testing = true
	g.touch_platform = true
	root.add_child(g)
	await process_frame
	g.session.begin(1,1927,0)
	g._activate()
	await process_frame
	g.hud._mobile = false
	for region: Rect2 in [Rect2(10,10,320,240), Rect2(50,25,800,620), Rect2(60,20,1130,620)]:
		g.hud._layout_in(region)
		for node: Control in [g.hud._task, g.hud._text, g.hud._alert]:
			var rect := node.get_rect()
			check(rect.size.x > 0 and rect.position.x >= region.position.x and rect.end.x <= region.end.x, "HUD text horizontal bounds %s, %s" % [region,rect])
	g.queue_free()
	await process_frame
	print("HUD responsive %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
