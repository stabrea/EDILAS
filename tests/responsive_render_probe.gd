extends SceneTree
const Game = preload("res://main.gd")
var g := Game.new()
var out := ""
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	out = "res://evidence/responsive-probe-%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(out)
	g.testing = true
	g.touch_platform = true
	root.add_child(g)
	for i in 10: await process_frame
	g.session.begin(1, 1927, 0)
	g._activate()
	var failures := 0
	for spec: Array in [["wide",Vector2i(1280,720)],["phone",Vector2i(640,320)],["fold",Vector2i(800,800)],["portrait",Vector2i(480,800)],["tiny",Vector2i(320,240)]]:
		DisplayServer.window_set_size(spec[1])
		for i in 15: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + spec[0] + "-game.png")
		for scale: float in [1.5,2.0]:
			g.controls.text_scale = scale
			g._open("root:settings")
			for i in 15: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out + spec[0] + "-settings-" + str(scale) + ".png")
			var rect := Rect2(Vector2.ZERO,g.folio.size)
			var ok := rect.encloses(g.folio.book.get_rect()) and rect.encloses(g.folio.footer.get_global_rect())
			print("CASE ",spec[0]," scale=",scale," pass=",ok," viewport=",g.folio.size)
			if not ok: failures += 1
			g._resume()
	await g.music.shutdown()
	g.queue_free()
	for i in 8: await process_frame
	OS.delay_msec(250)
	print("EVIDENCE ",ProjectSettings.globalize_path(out))
	quit(1 if failures else 0)
