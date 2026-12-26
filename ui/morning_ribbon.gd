extends Button
## The clock doubles as the way back to the pack, snack and full vitals.
## The existing objective label sits above this button for notice accessibility.
const F = preload("res://ui/folio.gd")
const Vitals = preload("res://ui/vitals.gd")
const Nutrition = preload("res://journey/nutrition.gd")
const HavenDay = preload("res://journey/haven_day.gd")
const State = preload("res://core/state.gd")
const LENS_WIDTH := 164.0
var time := ""
var _daylight := true
var _font_px := 18
var _clock_width := 0.0
var _has_goal := false
var _normal_task: StyleBox
var _plain := StyleBoxEmpty.new()

func _init() -> void:
	name = "MorningClock"
	focus_mode = FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	tooltip_text = "Show vitals and quick snack"
	for state: String in ["normal","hover","pressed"]:
		var ink := Color("#091a25e6") if state=="normal" else Color("#172c34f5")
		var trim := Color("#c19c5cba") if state=="normal" else F.GOLD
		var style := F.box(ink,trim)
		style.set_corner_radius_all(24)
		style.corner_detail = 8
		style.shadow_color = Color("#040c1366")
		style.shadow_size = 3
		add_theme_stylebox_override(state,style)
	hide()

func sync(s: State, task: Label, warning: String, peek: float) -> void:
	var calm: bool = HavenDay.active(s) and s.mode in ["field","room"]
	calm = calm and peek<=0 and warning.is_empty() and not s.battle.get("aggro",false)
	calm = calm and s.hp>s.max_hp*0.5 and Nutrition.level(s)>Nutrition.HUNGRY
	if not calm:
		clear(task)
		return
	if not visible:
		_normal_task = task.get_theme_stylebox("normal")
		task.add_theme_stylebox_override("normal",_plain)
		show()
	var now := "%02d:%02d" % [s.minute/60,s.minute%60]
	if time!=now:
		time = now
		_daylight = Vitals.daylight(s.minute)
		accessibility_name = time+" · "+tooltip_text
		queue_redraw()

func clear(task: Label) -> void:
	if visible:
		task.add_theme_stylebox_override("normal",_normal_task)
		hide()

func _wrap(label: Label, width: float) -> void:
	# On a foldable the minimum height can still describe the previous
	# width for one frame. Fit all freshly shaped lines right away.
	label.size.x = width
	var count := label.get_line_count()
	var margin := label.get_theme_stylebox("normal").get_minimum_size().y
	var spacing := label.get_theme_constant("line_spacing")
	label.size.y = margin+count*label.get_line_height()+maxi(0,count-1)*spacing

func arrange(safe: Rect2, task: Label, toast: Label, anchor: Rect2, compact: bool) -> void:
	var font := get_theme_default_font()
	var previous_width := _clock_width
	_font_px = task.get_theme_font_size("font_size")
	_has_goal = task.visible
	_clock_width = font.get_string_size("00:00",HORIZONTAL_ALIGNMENT_LEFT,-1,_font_px).x+ceilf(2.6*_font_px)
	if compact:
		# Retain the space above the interaction prompt and the notice buttons.
		position = anchor.position
		_clock_width = anchor.size.x
		size = Vector2((task.get_rect().end.x-position.x) if _has_goal else _clock_width,anchor.size.y*0.84)
		task.position.y = roundf(get_rect().get_center().y-task.size.y*0.5)
	else:
		# Leave enough room for the actual lens (7:4), including in narrow windows.
		var edge := anchor.position.x-safe.position.x
		var reserve := ceilf(LENS_WIDTH*0.665*1.75)+12 if safe.size.x>=700 else 0.0
		var limit := safe.size.x-edge*2-reserve
		var pad := ceilf(_font_px*0.8)
		var width := font.get_string_size(task.text,HORIZONTAL_ALIGNMENT_LEFT,-1,_font_px).x
		width = minf(width+4.0,maxf(1.0,limit-_clock_width-2*pad))
		_wrap(task,width)
		var h := maxf(font.get_height(_font_px),task.size.y if _has_goal else 0.0)
		size = Vector2(_clock_width+(width+2*pad if _has_goal else 0.0),maxf(48.0,h+16))
		position = Vector2(minf(safe.get_center().x-size.x*0.5,anchor.position.x+limit-size.x),anchor.position.y).round()
		task.position = Vector2(position.x+_clock_width+pad,get_rect().get_center().y-task.size.y*0.5).round()
		if toast.visible:
			_wrap(toast,minf(limit,630))
			toast.position = Vector2(minf(safe.get_center().x-toast.size.x*0.5,anchor.position.x+limit-toast.size.x),get_rect().end.y+8).round()
	if _clock_width!=previous_width:
		queue_redraw()

func _draw() -> void:
	var font := get_theme_default_font()
	var y := size.y*0.5
	var gap := _font_px*0.68
	var base := y+(font.get_ascent(_font_px)-font.get_descent(_font_px))*0.5
	var w := font.get_string_size(time,HORIZONTAL_ALIGNMENT_LEFT,-1,_font_px).x
	var start := (_clock_width-w-2*gap)*0.5
	var center := Vector2(start+gap*0.55,y)
	var radius := gap*0.46
	if _daylight:
		draw_circle(center,radius*0.74,F.GOLD,true,-1,true)
		for i: int in 8:
			var ray := Vector2.RIGHT.rotated(i*PI/4)*radius
			draw_line(center+ray*1.1,center+ray*1.55,F.GOLD,1.5,true)
	else:
		draw_arc(center,radius*1.2,-PI*0.35,PI*0.85,16,F.GOLD,2,true)
	draw_string(font,Vector2(start+2*gap,base).round(),time,HORIZONTAL_ALIGNMENT_LEFT,-1,_font_px,F.GOLD)
	if _has_goal:
		draw_line(Vector2(_clock_width,y-gap),Vector2(_clock_width,y+gap),Color("#c19c5caa"),1.0)
