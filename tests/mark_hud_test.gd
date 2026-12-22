extends SceneTree
const Shell = preload("res://ui/shell.gd")
const State = preload("res://core/state.gd")
const Art = preload("res://icons/icons.gd")
var checks := 0
var errors := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		printerr("FAIL mark HUD ",label)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var hud := Shell.new()
	root.add_child(hud)
	hud.setup(Art.new())
	var s := State.new()
	s.level = 2
	s.mark = {"points":18}
	hud._s = s
	hud.play(1.0,{"mark":"P"},false)
	check(hud.has_method("mark_points_text"),"cue API exists")
	if hud.has_method("mark_points_text"):
		check(hud.mark_points_text() == "","level-locked points hidden")
		s.level = 3
		check(hud.mark_points_text() == "Mark +18","unspent count visible")
		hud.refresh(s,"Haven",Vector2.ZERO,"","","",0.0)
		check(hud._buttons[6].text.contains("+18") and hud._buttons[6].tooltip_text.contains("18 unspent"),"toolbar Mark cue and accessible tooltip")
		s.mark.points = 0
		check(hud.mark_points_text() == "","spent points hidden")
		hud.refresh(s,"Haven",Vector2.ZERO,"","","",0.0)
		check(not hud._buttons[6].text.contains("+18"),"toolbar clears spent count")
		s.mark.points = 150
		check(hud.mark_points_text() == "Mark +150","large value accurate")
		hud._layout_compact(Rect2(0,0,1280,960),4.0)
		check(hud._task.position.x >= 536.0,"compact cue leaves objective clear")
	hud.queue_free()
	await process_frame
	print("Mark HUD ", checks, " checks, ",errors," failures")
	quit(1 if errors else 0)
