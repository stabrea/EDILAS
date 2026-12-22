extends SceneTree
const Game = preload("res://main.gd")
const Touch = preload("res://ui/touch.gd")
var g := Game.new()
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	g.testing = true
	g.touch_platform = true
	root.add_child(g)
	for i in 10: await process_frame
	g.session.begin(1,1927,0)
	g._activate()
	for spec: Array in [["wide",Vector2i(1280,720)],["phone",Vector2i(640,320)],["fold",Vector2i(800,800)],["portrait",Vector2i(480,800)]]:
		DisplayServer.window_set_size(spec[1])
		DisplayServer.window_set_position(Vector2i(200,100))
		for i in 30: await process_frame
		print("CASE ",spec[0]," pos=",DisplayServer.window_get_position()," winsize=",DisplayServer.window_get_size()," display_safe=",DisplayServer.get_display_safe_area()," touchsize=",g.touch.size," safe=",Touch.safe_bounds(g.touch.size)," button=",g.touch.button_rect("heavy"))
		g.touch._relayout()
		print("AFTER ",g.touch.button_rect("heavy"))
	await g.music.shutdown()
	g.queue_free()
	for i in 8: await process_frame
	OS.delay_msec(250)
	quit()
