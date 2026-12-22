extends SceneTree
const Probe = preload("res://tests/fixtures/folio_compact_probe.gd")
const Icons = preload("res://icons/icons.gd")
const Actors = preload("res://actors/actors.gd")
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	DisplayServer.window_set_size(Vector2i(320,240))
	var shell := Control.new()
	shell.size = Vector2(1280,960)
	root.add_child(shell)
	var page := Probe.new()
	shell.add_child(page)
	page.setup(Icons.new(),Actors.new())
	page.set_touch_mode(true)
	var items := []
	for i: int in 8: items.append({"id":"test%d" % i,"label":"Action %d" % i,"detail":"A longer explanatory action detail."})
	page.open_panel("root:settings",{"title":"Settings","body":"Options for the journey. Scroll down for more.","rows":items},1.5)
	for i: int in 20: await process_frame
	await RenderingServer.frame_post_draw
	var out := "res://evidence/compact-folio-%d.png" % OS.get_process_id()
	root.get_texture().get_image().save_png(out)
	print("CAPTURE ",ProjectSettings.globalize_path(out))
	shell.queue_free()
	await process_frame
	quit()
