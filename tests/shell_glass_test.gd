extends SceneTree
const Shell = preload("res://ui/shell.gd")
var failures := 0
var count := 0
func check(ok: bool, message: String) -> void:
	count += 1
	if not ok:
		failures += 1
		printerr("FAIL SHELL GLASS ", message)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var style: StyleBoxFlat = Shell.glass_style(Color("#0a1c23ed"), Color("#af9365"), 10)
	check(style is StyleBoxFlat,"valid panel style")
	check(style.bg_color.a >= 0.88 and style.bg_color.a < 1.0,"dark translucent backing for readability")
	check(style.corner_radius_top_left > 0 and style.corner_radius_bottom_right > 0,"rounded corners")
	check(style.border_width_top >= 1,"visible border")
	check(style.content_margin_left == 10,"preserved content inset")
	var shell := Shell.new()
	var icons = preload("res://icons/icons.gd").new()
	shell.setup(icons)
	root.add_child(shell)
	shell.show_title(true,1.0)
	for child: Button in shell._menu.get_children():
		check(child.accessibility_name == child.text and not child.text.is_empty(),"labeled title action " + child.text)
	check(shell._menu.primary.featured and shell._menu.primary.location != "","resume has a framed destination")
	shell.queue_free()
	await process_frame
	print("Shell glass %d checks, %d failures" % [count,failures])
	quit(1 if failures else 0)
