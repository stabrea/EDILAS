extends Control
## Freeze only the candidate list. The game checks reach and identity again at
## confirmation so moving out of range can never activate a different object.
signal picked(item:Dictionary)
signal dismissed
const Ink=preload("res://ui/hearth_ink.gd")
const Touch=preload("res://ui/touch.gd")
var index:=0
var items:Array[Dictionary]=[]
var _labels:Array[Button]=[]
var _marks:Array[Button]=[]
var confirm:Button
var _cycle:Button
var _close:Button
var _hint:Label
var _scroll:=ScrollContainer.new()
var _strip:=HBoxContainer.new()
var _scene:Node
var _area:=Rect2()
var _panel:=Rect2()
var _scale:=1.
var _text:=1.
var _gradient:=GradientTexture2D.new()
var _gold:=Color("ffdb8d")

func _ready()->void:
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_STOP
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_gradient.fill_from=Vector2(.5,0)
	_gradient.fill_to=Vector2(.5,1)
	_gradient.gradient=Gradient.new()
	_gradient.gradient.offsets=PackedFloat32Array([0.,.22,.46,1.])
	_gradient.gradient.colors=PackedColorArray([Color("07111a00"),Color("07151ac0"),Color("081a22fa"),Color("04111b")])
	_hint=Label.new()
	_hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_hint.add_theme_color_override("font_color",_gold)
	_hint.add_theme_color_override("font_outline_color",Color("101822"))
	_hint.add_theme_constant_override("outline_size",4)
	_hint.mouse_filter=MOUSE_FILTER_IGNORE
	_hint.clip_text=true
	add_child(_hint)
	add_child(_scroll)
	_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.follow_focus=true
	_scroll.add_child(_strip)
	_strip.add_theme_constant_override("separation",0)
	_close=_button(self,"Cancel","","close")
	_close.accessibility_name="Close nearby targets"
	_close.pressed.connect(cancel)
	_cycle=_button(self,"NextTarget","Next target","next")
	_cycle.pressed.connect(cycle)
	confirm=_button(self,"Confirm","","arrow")
	confirm.pressed.connect(confirm_target)
	for b in [confirm,_cycle]:
		b.button_down.connect(queue_redraw)
		b.button_up.connect(queue_redraw)
	resized.connect(_layout)

func _button(parent:Control,key:String,title:String,symbol:="")->Button:
	var b:=Button.new()
	b.name=key
	b.text=title
	b.accessibility_name=title
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	b.clip_text=true
	b.expand_icon=true
	b.alignment=HORIZONTAL_ALIGNMENT_CENTER
	b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
	if symbol!="":b.icon=Ink.icon(symbol)
	for style in ["normal","hover","pressed","disabled"]:
		b.add_theme_stylebox_override(style,StyleBoxEmpty.new())
	var focus:=StyleBoxFlat.new()
	focus.draw_center=false
	focus.border_color=Color("f7e6b9")
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus",focus)
	parent.add_child(b)
	return b

func _tint(b:Button,color:Color)->void:
	for key in ["font","font_pressed","font_hover","font_focus","icon_normal","icon_hover","icon_pressed","icon_focus"]:
		b.add_theme_color_override(key+"_color",color)

func present(field:Node,entries:Array[Dictionary],initial:int,factor:float)->void:
	if entries.is_empty():return
	_scene=field
	_text=clampf(factor,1.,2.)
	for old:Button in _labels+_marks:
		old.get_parent().remove_child(old)
		old.queue_free()
	_labels.clear()
	_marks.clear()
	items.assign(entries.duplicate(true))
	for i in items.size():
		var item:Dictionary=items[i]
		var b:=_button(_strip,"Option%d"%i,item.title)
		b.pressed.connect(choose.bind(i))
		b.tooltip_text=item.title
		_labels.append(b)
		var pin:=_button(self,"Marker%d"%i,"")
		pin.accessibility_name=item.title
		pin.focus_mode=FOCUS_NONE
		pin.pressed.connect(choose.bind(i))
		_marks.append(pin)
	index=clampi(initial,0,items.size()-1)
	show()
	_layout()
	choose(index)

func _layout()->void:
	if not visible or items.is_empty() or size.x<1.:return
	_area=Touch.safe_bounds(size)
	var a:=_area
	var u:=clampf(minf(a.size.x/1024.,a.size.y/720.),.5,1.42)
	_scale=u
	var hit:=minf(100.*u,a.size.y*.17)
	var w:=minf(956.*u,a.size.x-36.*u)
	var gap:=14.*u
	var base:=a.end.y-16.*u
	_panel=Rect2(Vector2(a.get_center().x-w*.5,base-hit*2.-55.*u),Vector2(w,hit*2.+55.*u))
	var left:=_panel.position.x
	var face:=roundi(25.*u*clampf(_text/1.45,1.,1.32))
	_close.position=Vector2(a.end.x-118.*u,a.position.y+12.*u)
	_close.size=Vector2.ONE*hit
	_close.add_theme_constant_override("icon_max_width",int(hit*.4))
	_close.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_tint(_close,Color("ffe2a1"))
	_hint.add_theme_font_size_override("font_size",roundi(20.*u*maxf(1.,_text/1.55)))
	_hint.position=_panel.position
	_hint.size=Vector2(w,49.*u)
	_scroll.position=Vector2(left,base-hit*2.-7.*u)
	_scroll.size=Vector2(w,hit)
	for b in _labels:
		b.add_theme_font_size_override("font_size",face)
		b.custom_minimum_size=Vector2(maxf(w/mini(3,items.size()),minf(w*.8,get_theme_default_font().get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,face).x+48.*u)),hit-3.*u)
	_cycle.position=Vector2(left,base-hit)
	_cycle.size=Vector2(w*.40,hit)
	confirm.position=Vector2(left+_cycle.size.x+gap,base-hit)
	confirm.size=Vector2(w-_cycle.size.x-gap,hit)
	for b in [_cycle,confirm]:
		b.add_theme_font_size_override("font_size",face)
		b.add_theme_constant_override("icon_max_width",int(32*u))
		b.add_theme_constant_override("h_separation",int(12*u))
		var style:=StyleBoxEmpty.new()
		style.content_margin_left=22.*u
		style.content_margin_right=17.*u
		for mode in ["normal","pressed","hover","focus"]:b.add_theme_stylebox_override(mode,style)
	_tint(_cycle,Color("fff4da"))
	_tint(confirm,Color("30220c"))
	_place_pins()
	_reveal.call_deferred()
	queue_redraw()

func _reveal()->void:
	if visible and index<_labels.size():_scroll.ensure_control_visible(_labels[index])

func _place_pins()->void:
	if not is_instance_valid(_scene):return
	var used:Array[Rect2]=[]
	var d:=88.*_scale
	for n in items.size():
		var i:=(n+index)%items.size()
		var a:Dictionary=items[i].anchor
		var point:Vector2=_scene.interaction_point(a)
		if _scene.use_3d and is_instance_valid(_scene._scene):
			var lens:Node=_scene._scene
			var h:=1.82 if a.kind in ["npc","room","town"] else 1.08
			point=lens.project(lens.interaction(a),h)
		var pin:=_marks[i]
		if not point.is_finite() or not _area.has_point(point):
			pin.hide()
			continue
		var mid:=Vector2(clampf(point.x,_area.position.x+d*.5,_area.end.x-d*.5),clampf(point.y-d*.25,_area.position.y+d*.5,_panel.position.y-d*.5))
		var r:=Rect2(mid-Vector2.ONE*d*.5,Vector2.ONE*d)
		var clash:=r.intersects(_close.get_rect()) or used.any(func(v:Rect2)->bool:return v.intersects(r))
		pin.visible=not clash
		if clash:continue
		used.append(r)
		pin.position=r.position
		pin.size=r.size

func choose(i:int)->void:
	if not visible or i<0 or i>=items.size():return
	index=i
	_hint.text="N E A R B Y      /      %d  OF  %d"%[index+1,items.size()]
	confirm.text=items[index].action
	confirm.accessibility_name=confirm.text
	confirm.tooltip_text=confirm.text
	for n in _labels.size():
		var b:=_labels[n]
		_tint(b,_gold if n==i else Color("d2e0df"))
		var style:=StyleBoxFlat.new()
		style.bg_color=Color("ffe3a016") if n==i else Color.TRANSPARENT
		style.border_width_bottom=3 if n==i else 0
		style.border_color=_gold
		b.add_theme_stylebox_override("normal",style)
	_place_pins()
	_reveal.call_deferred()
	queue_redraw()

func cycle()->void:
	if visible and not items.is_empty():choose((index+1)%items.size())

func confirm_target()->void:
	if not visible or items.is_empty():return
	var item:=items[index].anchor as Dictionary
	hide()
	picked.emit(item)

func cancel()->void:
	if not visible:return
	hide()
	dismissed.emit()

func _input(e:InputEvent)->void:
	if not visible or not e.is_pressed() or e.is_echo():return
	if e.is_action_pressed("ui_cancel") or e.is_action_pressed("ed_pause"):
		get_viewport().set_input_as_handled()
		cancel()
	elif e.is_action_pressed("ed_next"):
		get_viewport().set_input_as_handled()
		cycle()
	elif e.is_action_pressed("ed_interact"):
		get_viewport().set_input_as_handled()
		confirm_target()

func _plate(b:Button,fill:Color,outline:Color)->void:
	var r:=b.get_rect().grow_individual(0,-6*_scale,0,-6*_scale)
	var k:=11.*_scale
	var p:=r.position
	var z:=r.end
	var path:=PackedVector2Array([p+Vector2(k,0),Vector2(z.x-k,p.y),Vector2(z.x,p.y+k),z-Vector2(0,k),z-Vector2(k,0),Vector2(p.x+k,z.y),Vector2(p.x,z.y-k),p+Vector2(0,k),p+Vector2(k,0)])
	draw_colored_polygon(path,fill.darkened(.17) if b.button_pressed else fill)
	draw_polyline(path,outline,1.9*_scale,true)

func _draw()->void:
	if not visible or items.is_empty():return
	var u:=_scale
	var start:=_panel.position.y-55*u
	draw_texture_rect(_gradient,Rect2(0,start,size.x,size.y-start),false)
	for n in _marks.size():
		if not _marks[n].visible:continue
		var pt:=_marks[n].get_rect().get_center()
		draw_circle(pt,(24 if n==index else 12)*u,Color("091820bd"),true,-1,true)
		if n==index:Ink.glyph(self,"pin",pt,48*u,_gold)
		else:
			var pts:=PackedVector2Array([pt+Vector2.UP*8*u,pt+Vector2.RIGHT*8*u,pt+Vector2.DOWN*8*u,pt+Vector2.LEFT*8*u])
			draw_colored_polygon(pts,Color("fff2d5"))
	var pos:=_close.get_rect().get_center()
	draw_circle(pos,36*u,Color("0b2229da"),true,-1,true)
	draw_arc(pos,36*u,0,TAU,52,_gold,1.4*u,true)
	var y:=_hint.get_rect().get_center().y
	for sign_x:float in [-1.,1.]:
		draw_line(Vector2(_panel.get_center().x+sign_x*172*u,y),Vector2(_panel.get_center().x+sign_x*_panel.size.x*.48,y),Color("f2d995aa"),1.4*u,true)
	_plate(_cycle,Color("122a32ed"),Color("c3ad756e"))
	_plate(confirm,Color("ffdc95"),Color("fff2bc"))
