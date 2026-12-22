extends SceneTree
const Touch = preload("res://ui/touch.gd")
var checks := 0
var failures := 0
func check(v: bool, name: String) -> void:
	checks += 1
	if not v:
		failures += 1
		printerr("TOUCH VISIBILITY FAIL ", name)
func _initialize() -> void:
	var t = Touch.new()
	var idle: Dictionary = t.visual_style(false)
	var active: Dictionary = t.visual_style(true)
	check(idle.fill.a <= 0.35, "idle controls let terrain show through")
	check(idle.label.a >= 0.95, "idle labels remain legible")
	check(active.fill.a >= 0.75 and active.outline_width > idle.outline_width, "pressed state visibly distinct by opacity and line weight")
	t._update_fade(3.1)
	check(t.visual_style(false).fill.a < idle.fill.a and t.visual_style(false).label.a < idle.label.a, "inactive controls fade without changing bounds")
	check(t.visual_style(true).fill.a == active.fill.a, "pressed control remains bright while other controls fade")
	t.reveal_controls()
	check(t.visual_style(false).fill.a == idle.fill.a, "new touch reveals all controls")
	t.set_high_contrast(true)
	t._update_fade(8.0)
	check(t.visual_style(false).fill.a >= 0.7 and t.visual_style(false).label.a >= 0.95, "high contrast remains visible even when idle")
	t.set_high_contrast(false)
	check(t.visual_style(false).fill.a <= 0.35, "high contrast setting can be turned off")
	t.free()
	print("Touch visibility: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
