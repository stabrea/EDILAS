extends SceneTree
const Folio = preload("res://ui/folio.gd")
const Probe = preload("res://tests/fixtures/folio_compact_probe.gd")
const Icons = preload("res://icons/icons.gd")
const Actors = preload("res://actors/actors.gd")
var checks := 0
var fails := 0
func check(ok: bool, name: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		printerr("FAIL compact folio ",name)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var shell := Control.new()
	shell.size = Vector2(1280,960)
	root.add_child(shell)
	var page := Probe.new()
	shell.add_child(page)
	page.setup(Icons.new(),Actors.new())
	page.set_touch_mode(true)
	check(is_equal_approx(page._effective_scale(1.5,0),1.5),"ordinary layout unchanged")
	check(page._effective_scale(1.5,4.0) >= 44.0/15.0,"small text reaches 11 physical px")
	check(page._effective_scale(2.0,4.0) > page._effective_scale(1.5,4.0),"larger text preference increases font")
	var items := []
	for i: int in 8: items.append({"id":"test%d" % i,"label":"Action %d" % i,"detail":"A longer explanatory action detail."})
	page.open_panel("root:settings",{"title":"Settings","body":"Options for the journey.","rows":items},1.5)
	for i: int in 10: await process_frame
	check(page.compact,"compact flag")
	check(page.scroll.size.y >= 200.0,"scroll viewport has space")
	check(page.footer.get_theme_font_size("font_size") >= 44,"footer text at least 11px")
	var back := page.book.find_child("Back",true,false) as Button
	check(back != null and back.custom_minimum_size.y >= 192,"back target at least 48px")
	for row: Button in page.rows:
		check(row.custom_minimum_size.y >= 192,"action target at least 48px")
	page.scroll.ensure_control_visible(page.rows.back())
	for i: int in 5: await process_frame
	check(page.scroll.scroll_vertical > 0,"last action scrolls into view")
	check(page.scroll.get_global_rect().intersects(page.rows.back().get_global_rect()),"last action reachable")
	var chosen := [""]
	page.selected.connect(func(id: String) -> void: chosen[0] = id)
	var center: Vector2 = page.rows.back().get_global_rect().get_center()
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = center
		event.pressed = down
		root.push_input(event,true)
		await process_frame
	check(chosen[0] == "test7","last scrolled action activates through viewport input")
	page.ratio = 0.0
	page._update_compact_on_resize()
	for i: int in 5: await process_frame
	check(not page.compact and is_equal_approx(page.font_scale,1.5),"resize to normal restores requested scale")
	page.ratio = 4.0
	page._update_compact_on_resize()
	for i: int in 5: await process_frame
	check(page.compact and page.font_scale >= 44.0/15.0,"resize back restores compact scale")
	shell.queue_free()
	await process_frame
	print("Compact folio ",checks," checks, ",fails," failures")
	quit(1 if fails else 0)
