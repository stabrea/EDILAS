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
	g.set_process(false)
	g.set_physics_process(false)
	for factor: float in [1.5,2.0]:
		g.hud.play(factor,g._keys,true)
		g.hud._task.text = "Take the Spirit Ember from the farmhouse hearth   ·   5m"
		g.hud._task.show()
		g.hud._text.text = "The path leads west."
		g.hud._text.show()
		for area: Rect2 in [Rect2(0,0,1680,720),Rect2(0,0,1280,1150)]:
			for i in 4:
				g.hud._layout_in(area)
				await process_frame
			var quest: Label = g.hud._task
			check(quest.get_line_count()==quest.get_visible_line_count(),"objective fully visible "+str([factor,area,quest.get_rect()]))
			check(not quest.get_rect().intersects(g.hud._text.get_rect()),"toast below full objective")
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
