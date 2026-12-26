extends RefCounted
## Mobile field HUD. The portrait and survey both use their own small,
## independent world. Rerender the face only after an appearance change.
const Ink = preload("res://ui/hearth_ink.gd")
const State = preload("res://core/state.gd")
const Vitals = preload("res://ui/vitals.gd")
const Hero = preload("res://pilgrimage3d/hero.gd")
const Look = preload("res://actors/appearance.gd")
const Day = preload("res://journey/haven_day.gd")
const Household = preload("res://community/household.gd")
const Relief = preload("res://ui/relief_map.gd")
const DARK := Color("#05131cee")
const GOLD := Color("#ffdb92")
const PAPER := Color("#fff3d2")
const DANGER := Color("#ffab8e")
const AURA := Color("#89e9bf")
const SHORT := {
	"Take the Spirit Ember from the farmhouse hearth":"Farmhouse hearth",
	"Draw Purified Water at Haven’s well":"Haven’s well",
	"Meet Thomas at Haven’s Community Hall":"Meet Thomas",
	"Bring Crystal Dust home from the Old Mines":"Old Mines",
	"Renew the ward at Eldric’s altar":"Eldric’s altar",
	"Defeat one foe to open the stairs":"Defeat a foe",
	"Return through the gate at the crossroads":"Crossroads gate"
}
var pack: Button
var pause: Button
var _portrait: SubViewport
var _model: Hero
var _look: Dictionary
var _years := -1
var _linen := false
var _top := GradientTexture2D.new()
var _mist := GradientTexture2D.new()
var _pulse := GradientTexture2D.new()
var _button := GradientTexture2D.new()
var _dialog := StyleBoxFlat.new()
var _plain := StyleBoxEmpty.new()
var _px := 1.
var _safe := Rect2()
var _vit := Rect2()
var _bar := Rect2()
var _quest := Rect2()
var _peek := false
var _fed := false
var _vitals_line := ""
var _clock_line := ""
var _food_line := ""
var _full := ""
var _touches := {}
var _caption: String = ""
var _notice := StyleBoxFlat.new()
var _small_feedback := StyleBoxFlat.new()
var _alert := StyleBoxFlat.new()

static func _fade(tex: GradientTexture2D,colors: PackedColorArray,radial:=false,horizontal:=false)->void:
	tex.gradient=Gradient.new()
	tex.gradient.colors=colors
	var stops:=PackedFloat32Array()
	for k in colors.size():
		stops.append(float(k)/(colors.size()-1))
	tex.gradient.offsets=stops
	tex.width=128
	tex.height=128
	tex.fill=GradientTexture2D.FILL_RADIAL if radial else GradientTexture2D.FILL_LINEAR
	tex.fill_from=Vector2(.5,.5) if radial else Vector2.ZERO
	tex.fill_to=Vector2(1.,.5) if radial else Vector2.RIGHT if horizontal else Vector2.DOWN

func _blank(b:Button)->void:
	b.flat=true
	b.clip_text=true
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for k in ["normal","hover","disabled","focus","pressed"]:
		b.add_theme_stylebox_override(k,_plain)

func _make(h:Control,id:String,label:String)->Button:
	var b:=Button.new()
	b.name=label
	b.accessibility_name=label
	_blank(b)
	b.pressed.connect(h._press.bind(id))
	b.hide()
	h.add_child(b)
	return b

func setup(h:Control)->void:
	pack=_make(h,"inventory","Pack")
	pause=_make(h,"pause","Pause")
	_fade(_top,PackedColorArray([Color("#06121cb8"),Color("#06131b38"),Color("#06131b00")]))
	_fade(_mist,PackedColorArray([Color("#07161c00"),Color("#07161cb0"),Color("#0d1a22df"),Color("#07161cb0"),Color("#07161c00")]),false,true)
	_fade(_pulse,PackedColorArray([Color("#071621c4"),Color("#081b2580"),Color("#07171b00")]),true)
	_fade(_button,PackedColorArray([Color("#264245ec"),Color("#0b2028e6"),Color("#081823d4")]),true)
	_dialog.bg_color=Color("#081a22e8")
	_dialog.border_color=Color("#dcb56e93")
	_dialog.set_border_width_all(1)
	_dialog.set_corner_radius_all(13)
	_dialog.shadow_color=Color("#00000044")
	_dialog.shadow_size=6
	_notice=_dialog.duplicate()
	_notice.bg_color=Color("#081922e5")
	_notice.content_margin_left=11.
	_notice.content_margin_right=11.
	_small_feedback=_notice.duplicate()
	_small_feedback.set_corner_radius_all(6)
	_alert=_notice.duplicate()
	_alert.bg_color=Color("#21191cf1")
	_alert.border_color=Color("#f0b367ad")
	h.visibility_changed.connect(cancel_touches)
	h.resized.connect(cancel_touches)

func cancel_touches()->void:
	_touches.clear()

func hide()->void:
	pack.hide()
	pause.hide()
	_touches.clear()

func prepare(h:Control)->void:
	_blank(h._held)
	_blank(h._meal)
	h._held.tooltip_text=""
	h._tool_scroll.hide()
	h._tool_prev.hide()
	h._tool_next.hide()
	h._prompt.hide()
	pack.show()
	pause.show()
	for key in h._notice_buttons:
		_blank(key)
		key.text=""
		key.custom_minimum_size=Vector2.ZERO
	for node:Label in [h._task,h._text,h._alert]:
		node.clip_text=true
		node.mouse_filter=Control.MOUSE_FILTER_IGNORE
		node.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		node.autowrap_mode=TextServer.AUTOWRAP_OFF
		node.max_lines_visible=1
		node.add_theme_stylebox_override("normal",_plain)
		node.add_theme_color_override("font_shadow_color",Color("#020b18cf"))
		node.add_theme_constant_override("shadow_offset_x",1)
		node.add_theme_constant_override("shadow_offset_y",2)
	_touches.clear()

func _light(position3:Vector3,tone:Color,energy:float)->void:
	var sun:=DirectionalLight3D.new()
	sun.light_color=tone
	sun.light_energy=energy
	_portrait.add_child(sun)
	sun.look_at_from_position(position3,Vector3.ZERO,Vector3.UP)

func _portrait_ready(h:Control)->void:
	_portrait=SubViewport.new()
	_portrait.name="PilgrimPortrait"
	_portrait.own_world_3d=true
	_portrait.transparent_bg=true
	_portrait.gui_disable_input=true
	_portrait.positional_shadow_atlas_size=0
	_portrait.size=Vector2i(176,176)
	_portrait.render_target_update_mode=SubViewport.UPDATE_DISABLED
	h.add_child(_portrait)
	var lens:=Camera3D.new()
	lens.current=true
	lens.fov=30
	lens.near=.05
	lens.far=6.
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color.TRANSPARENT
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#d6dee7")
	env.ambient_light_energy=.63
	lens.environment=env
	_portrait.add_child(lens)
	lens.look_at_from_position(Vector3(.02,1.695,.91),Vector3.UP*1.64,Vector3.UP)
	_light(Vector3(-3.8,4,5),Color("#ffe3c5"),1.45)
	_light(Vector3(4,1,3),Color("#bad1ff"),.50)
	_light(Vector3(2,2,-4),Color("#ffdd95"),1.2)
	_model=Hero.new()
	_portrait.add_child(_model)

func _face(h:Control,s:State)->void:
	var look:=Look.from_state(s)
	var years:=Household.age(s)
	var linen:=Day.linen(s)
	if linen:
		look.hood=1
		look.outfit=0
	var armor:=Hero.armor_for(s)
	if look==_look and years==_years and linen==_linen and _model and _model._armor==armor:return
	if not _portrait:_portrait_ready(h)
	_look=look
	_years=years
	_linen=linen
	_model.set_years(years)
	_model.set_armor(armor)
	_model.configure(look,true,linen)
	_model.pose(0.,0.,"idle",0.)
	_portrait.render_target_update_mode=SubViewport.UPDATE_ONCE

static func _brief(full:String)->String:
	var parts:=full.strip_edges().split("·",false)
	if parts.is_empty():return ""
	var task:String=parts[0].strip_edges()
	if task.begins_with("Pinned") and parts.size()>1:task=parts[1].strip_edges()
	task=SHORT.get(task,task)
	var tail:=parts[parts.size()-1].strip_edges()
	if parts.size()>1 and tail.left(1).is_valid_int() and (tail.ends_with("m") or tail.ends_with("m direct")):
		task+="  ·  "+tail.trim_suffix(" direct")
	elif tail=="Path blocked":
		return "Path blocked"
	return task

func refresh(h:Control,s:State)->void:
	_face(h,s)
	_full=h._target
	h._task.text=_brief(_full)
	h._task.accessibility_name=_full
	h._prompt.hide()
	h._held.show()
	h._held.accessibility_name="Show vitals. Level %d. Health %s. Stamina %s. %d%% full." % [s.level,Vitals.hp_text(s.hp,s.max_hp),Vitals.hp_text(s.stamina,s.max_stamina),ceili(h._fullness)]
	h._held.tooltip_text=""
	_peek=h._peek_left>0.
	_fed=h.hearth_combat or s.battle.get("aggro",false) or h._fullness<=60.
	_vitals_line="HP %d/%d   SP %d/%d"%[ceili(s.hp),ceili(s.max_hp),ceili(s.stamina),ceili(s.max_stamina)]
	_clock_line="%s  ·  %02d:%02d"%[h._heading,s.minute/60,s.minute%60]
	_food_line="%d%%"%ceili(h._fullness)
	h._meal.visible=_peek or (not h._quick_id.is_empty() and (h._fullness<=60. or s.hp<=s.max_hp*.75))
	if h._heading.begins_with("Build   ·"):
		pause.hide()
		pack.hide()
	else:
		pause.show()
		pack.show()

func _place(b: Control,area:Rect2)->void:
	b.position=area.position.round()
	b.size=area.size.round()

func _place_note(label:Label,hot:Button,area:Rect2,pts:int,theme:StyleBox,caption:String)->void:
	if label.get_theme_font_size("font_size")!=pts:label.add_theme_font_size_override("font_size",pts)
	if label.get_theme_stylebox("normal")!=theme:label.add_theme_stylebox_override("normal",theme)
	_place(label,area)
	hot.visible=label.visible and not label.text.is_empty()
	hot.accessibility_name=caption
	_place(hot,area)

func layout(h:Control,safe:Rect2,ratio:float)->void:
	_safe=safe
	var factor:float=h._theme_scale
	_px=clampf(minf(safe.size.x/1280.,safe.size.y/720.),.66,1.25)
	var pad:=floorf(minf(36.*_px,safe.size.x*.028))
	var head:=floorf(12.*_px)
	var hit:=floorf(minf(maxf(96.,48.*ratio),safe.size.x*.162))
	var side:=maxf(hit,100.*_px)
	var top:=safe.position.y+head
	var map_side:=Relief.diameter(safe)
	var gap:=roundf(10.*_px)
	var outer:=safe.end.x-pad-map_side-gap
	_place(pause,Rect2(outer-hit,top,hit,hit))
	_place(pack,Rect2(outer-hit*2.-gap,top,hit,hit))
	# Zero-height rail. The dial hangs from this anchor without covering
	# the buttons. Extra rows below the top rail keep the center clear.
	h._region=Rect2(safe.end.x-pad-map_side,top+6.,map_side,0)
	var left:=safe.position.x+pad
	_place(h._held,Rect2(left,top+4.*_px,side,side))
	var life_width:=minf(263.*_px,safe.size.x*.211)
	if ratio>3.:life_width=minf(life_width,safe.size.x*.16)
	var vital_x:float=h._held.get_rect().end.x+gap
	_bar=Rect2(vital_x,h._held.get_rect().get_center().y-26.*_px,life_width,52.*_px)
	var status_end:float=_bar.end.x
	h._status=Rect2(Vector2(left,top),Vector2(status_end-left,side+5.*_px))
	var start:=ceilf(status_end+gap+11.*_px)
	var end:=floorf(pack.position.x-gap)
	var slot:=Rect2(start,top,maxf(1,end-start),side)
	var px:=maxi(16,roundi(maxf(25.*_px*minf(factor,1.22),10.*ratio)))
	var measure:=h.get_theme_default_font()
	var label:Label=h._task
	# The portrait and action icons stay fixed when the player rotates or
	# changes objectives. Preserve the distance even for a very long pin.
	var free_width:=maxf(1.,slot.size.x-54.*_px)
	var title:=label.text
	var width:=measure.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var floor_px:=maxi(roundi(10.*ratio),floori(px*.81))
	if width>free_width:
		px=maxi(floor_px,floori(px*free_width/width))
		width=measure.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		if width>free_width and title.contains("  ·  "):
			var suffix:="  ·  "+title.get_slice("  ·  ",1)
			var stem:=title.get_slice("  ·  ",0)
			while stem.length()>1 and width>free_width:
				stem=stem.left(-1).strip_edges()
				title=stem+"…"+suffix
				width=measure.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
			if width>free_width:title=suffix.trim_prefix("  ·  ")
			label.text=title
	var span:=minf(width+54.*_px,slot.size.x)
	var center:=clampf(safe.get_center().x,slot.position.x+span*.5,slot.end.x-span*.5)
	_caption=title
	_quest=Rect2(center-span*.5,top,span,slot.size.y)
	_place_note(label,h._notice_buttons[0],Rect2(_quest.position+Vector2(39.*_px,0),Vector2(maxf(_quest.size.x-46.*_px,1.),_quest.size.y)),px,_plain,h._target)
	_place(h._notice_buttons[0],_quest)
	var snack:=floorf(maxf(hit,108.*maxf(1.,_px)))
	var lower:float=maxf(h._status.end.y,slot.end.y)+gap
	var stats_width:=maxf(h._status.size.x,minf(398.*_px,slot.position.x-left))
	_vit=Rect2(left,lower,stats_width,snack)
	_place(h._meal,Rect2(_vit.end.x-snack if _peek else left,lower,snack,snack))
	var x:float=_vit.end.x+gap if _peek else left+(snack+gap if h._meal.visible else 0.)
	var right:=safe.end.x-pad-map_side-gap*2.
	var note_w:=minf(600.*_px,right-x)
	var note_px:=maxi(roundi(maxf(22.*_px*minf(factor,1.23),10.*ratio)),16)
	var note_h:=maxf(note_px*1.38+18.*_px,32.*ratio)
	for n:Label in [h._text,h._alert]:
		n.max_lines_visible=1 if h._compact else 2
		n.autowrap_mode=TextServer.AUTOWRAP_OFF if h._compact else TextServer.AUTOWRAP_WORD_SMART
		n.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if not h._compact and (h._text.visible or h._alert.visible):
		var char_width:=measure.get_string_size(h._text.text,HORIZONTAL_ALIGNMENT_LEFT,-1,note_px).x if h._text.visible else 0.
		if h._alert.visible:char_width=maxf(char_width,measure.get_string_size(h._alert.text,HORIZONTAL_ALIGNMENT_LEFT,-1,note_px).x)
		if char_width+32.*_px>note_w or (h._text.visible and h._alert.visible):note_h=maxf(note_h,ceilf(2.65*note_px+19.*_px))
		else:note_w=minf(note_w,maxf(168.*_px,char_width+36.*_px))
	var msg:=Rect2(x,lower,note_w,note_h)
	var alert_box:=Rect2(x,lower+note_h+gap,note_w,note_h)
	if h._alert.visible and h._text.visible:
		if (right-x)>2.*272.*_px or h._compact:
			var half:float=minf(500.*_px,(right-x-gap)*.5)
			msg.size.x=half
			alert_box=Rect2(x+half+gap,lower,half,note_h)
	elif h._alert.visible:
		alert_box.position.y=lower
		msg.position.y=alert_box.end.y+gap
	_place_note(h._text,h._notice_buttons[1],msg,note_px,_small_feedback if ratio>3. else _notice,h._text.text)
	_place_note(h._alert,h._notice_buttons[2],alert_box,note_px,_alert,h._alert.text)
	h._prompt.hide()
	h._prompt.clip_text=true
	h._prompt.position=Vector2(safe.position.x,safe.position.y)
	h._prompt.size=Vector2.ZERO
	h._prompt.add_theme_font_size_override("font_size",note_px)
	h.queue_redraw()

func press_notice(h: Control,label:Label)->void:
	if label==h._task and not h._compact and _full==label.text:
		h._press("journal")
	else:
		h.notice_requested.emit(_full if label==h._task and label.text==_caption and not _full.is_empty() and (_caption==_brief(_full) or _caption.contains("…")) else label.text)


func _label(c:Control,rect:Rect2,text:String,px:float,color:Color,align:=HORIZONTAL_ALIGNMENT_CENTER)->void:
	var font:=c.get_theme_default_font()
	var pts:=maxi(1,roundi(px))
	var actual:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,pts).x
	if actual>rect.size.x:pts=maxi(1,floori(pts*rect.size.x/actual))
	var at:=Vector2(rect.position.x,rect.get_center().y+(font.get_ascent(pts)-font.get_descent(pts))*.5).round()
	c.draw_string_outline(font,at,text,align,rect.size.x,pts,maxi(1,roundi(4.*_px)),DARK)
	c.draw_string(font,at,text,align,rect.size.x,pts,color)

func _disc(c:Control,center:Vector2,r:float,hot:bool,high:bool)->void:
	var rim:=GOLD if high or hot else Color("#ffdb92c0")
	c.draw_circle(center,r+3.*_px,Color("#020d15a4"),true,-1,true)
	c.draw_circle(center,r,DARK if high else Color("#071b2599"),true,-1,true)
	var points:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for i in 48:
		var ray:=Vector2.from_angle(i*TAU/48)
		points.append(center+ray*r)
		uv.append(.5*(Vector2.ONE+ray))
	c.draw_polygon(points,PackedColorArray([Color.WHITE]),uv,_button)
	c.draw_arc(center,r,0,TAU,64,rim,1.9*_px,true)
	c.draw_arc(center,r-5.*_px,0,TAU,64,Color(rim,.20),1.25*_px,true)

func _round(c:Control,b:Button,id:String)->void:
	if not b.visible:return
	var center:=b.get_rect().get_center()
	var r:=minf(b.size.x*.38,34.*_px)
	_disc(c,center,r,b.button_pressed or b.is_hovered(),c.hearth_contrast)
	Ink.draw(c,id,Rect2(center-Vector2.ONE*r*.51,Vector2.ONE*r*1.02),PAPER)

func _avatar(c:Control,b:Button,s:State)->void:
	var center:=b.get_rect().get_center()
	var r:=minf(b.size.x*.43,48.*_px)
	if c._compact:r=b.size.x*.38
	_disc(c,center,r+4.*_px,false,c.hearth_contrast)
	var points:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for i in 48:
		var ray:=Vector2.from_angle(i*TAU/48)
		points.append(center+ray*r)
		uv.append(.5*(Vector2.ONE+ray))
	if _portrait:
		c.draw_polygon(points,PackedColorArray([Color.WHITE]),uv,_portrait.get_texture())
	c.draw_arc(center,r,0,TAU,64,GOLD,2.*_px,true)
	var jewel:=center+Vector2(.71,.76)*r
	var vertices:=PackedVector2Array()
	for i in 4:
		vertices.append(jewel+Vector2.from_angle(i*PI*.5)*r*.525)
	c.draw_colored_polygon(vertices,Color("#0b202b"))
	vertices.append(vertices[0])
	c.draw_polyline(vertices,GOLD,1.55*_px,true)
	_label(c,Rect2(jewel-Vector2.ONE*r*.335,Vector2.ONE*r*.67),str(s.level),r*.45,PAPER)

func _hearts(c:Control,s:State)->void:
	var step:=_bar.size.x/10.17
	var side:=minf(step*.975,30.*_px)
	var start:=Vector2(_bar.position.x,_bar.get_center().y-21.*_px)
	if c._compact: start.y=_bar.get_center().y-side*1.25
	var full:=Ink.icon("heart_full")
	var empty:=Ink.icon("heart_empty")
	for n in 10:
		var position:=start+Vector2((n+(.17 if n>=5 else 0.))*step,0.)
		var box:=Rect2(position,Vector2.ONE*side)
		var left:=Vitals.fraction(s.hp,s.max_hp,n,10)
		if left<1.:c.draw_texture_rect(empty,box,false)
		if left>=1.:
			c.draw_texture_rect(full,box,false)
		elif left>0.:
			var slice:=.06+.88*left
			box.size.x*=slice
			c.draw_texture_rect_region(full,box,Rect2(0,0,full.get_width()*slice,full.get_height()))
	var from:=Vector2(start.x+4.*_px,start.y+side+10.*_px)
	var end:=Vector2(_bar.end.x-4.*_px,from.y)
	c.draw_line(from-Vector2.RIGHT*3.,end+Vector2.RIGHT*3.,Color("#06161def"),10.*_px,true)
	c.draw_line(from-Vector2.RIGHT,end+Vector2.RIGHT,Color("#46716ce0"),6.*_px,true)
	var to:=from.lerp(end,clampf(s.stamina/maxf(1.,s.max_stamina),0.,1.))
	if to.x>from.x:
		c.draw_line(from,to,AURA,5.*_px,true)
		c.draw_line(from-Vector2.DOWN*_px,to-Vector2.DOWN*_px,Color("#c4ffd9"),1.8*_px,true)
	if _fed:
		var glyph:=Vector2(from.x+7.*_px,from.y+24.*_px)
		Ink.draw(c,"food",Rect2(glyph-Vector2.ONE*12.*_px,Vector2.ONE*24.*_px),DANGER if c._fullness<=25. else GOLD)
		_label(c,Rect2(glyph+Vector2(18,-13)*_px,Vector2(76,26)*_px),_food_line,20.*_px,PAPER,HORIZONTAL_ALIGNMENT_LEFT)

func _peek_vitals(c:Control,s:State)->void:
	if _peek:
		c.draw_style_box(_dialog,_vit)
		var region:=_vit.grow(-11.*_px)
		region.size.x-=c._meal.size.x
		var line:=Rect2(region.position,Vector2(region.size.x,region.size.y/3.))
		_label(c,line,_vitals_line,21.*_px,PAPER)
		line.position.y+=line.size.y
		_label(c,line,_clock_line,21.*_px,GOLD)
		line.position.y+=line.size.y
		_label(c,line,"%s full   ·   %dg   ·   %s"%[_food_line,s.gold,s.weather.capitalize()],19.*_px,Color("#c3e7dc"))
	if c._meal.visible:
		var b: Button=c._meal
		var at:=b.get_rect().get_center()
		var r:=minf(b.size.x*.35,39.*_px)
		_disc(c,at,r,b.button_pressed,c.hearth_contrast)
		if c._meal_art:
			c.draw_texture_rect(c._meal_art,Rect2(at-Vector2.ONE*r*.68,Vector2.ONE*r*1.36),false)
		var qty: String="Eat ×%d"%s.count(c._quick_id) if not c._quick_id.is_empty() else ("Full" if c._fullness>=99. else "No food")
		_label(c,Rect2(at+Vector2(-r,r*.62),Vector2(2.*r,r*.7)),qty,18.*_px,PAPER)

func _objective(c:Control)->void:
	if not c._task.visible:return
	var center:=_quest.get_center()
	var strip:=Rect2(_quest.position.x,center.y-_quest.size.y*.37,_quest.size.x,_quest.size.y*.74)
	var box:=strip.grow_individual(35.*_px,0,35.*_px,0)
	c.draw_texture_rect(_mist,box,false,Color.WHITE)
	if c.hearth_contrast:
		c.draw_style_box(_dialog,strip)
	var size:=31.*_px
	var pin:=Vector2(strip.position.x+20.*_px,center.y)
	Ink.draw(c,"pin",Rect2(pin-Vector2.ONE*size*.5,Vector2.ONE*size),GOLD)
	var start:=strip.position+Vector2.DOWN*strip.size.y
	c.draw_line(start,strip.end,Color("#f8d88b8a"),1.75*_px,true)
	var aim:Vector2=c._goal
	if aim.length()>80.:
		var d:=aim.normalized()
		var side:=d.orthogonal()
		var a:=Vector2(center.x,strip.end.y)
		var arrow:=PackedVector2Array([a+d*11.*_px,a+(-d*.8+side*.8)*11.*_px,a-d*3.*_px,a+(-d*.8-side*.8)*11.*_px])
		c.draw_polyline(arrow+PackedVector2Array([arrow[0]]),DARK,4.*_px,true)
		c.draw_colored_polygon(arrow,GOLD)

func paint(c:Control,s:State)->void:
	c.draw_texture_rect(_top,Rect2(_safe.position,Vector2(_safe.size.x,168.*_px)),false)
	if c.hearth_contrast:c.draw_style_box(_dialog,c._status)
	c.draw_texture_rect(_pulse,c._status.grow(32.*_px),false)
	_avatar(c,c._held,s)
	_hearts(c,s)
	_round(c,pack,"bag")
	_round(c,pause,"menu")
	_objective(c)
	_peek_vitals(c,s)

func input(h:Control,event:InputEvent)->void:
	# Native second fingers must work even while the first thumb steers.
	# The emulated first-mouse event must never fire a second menu.
	if event is InputEventScreenDrag:
		if _touches.has(event.index):h.get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		var finger:int=event.index
		if _touches.has(finger):
			var b:Button=_touches[finger]
			h.get_viewport().set_input_as_handled()
			if not event.pressed or event.canceled:
				_touches.erase(finger)
				if not event.canceled and b.visible and b.get_global_rect().has_point(event.position):b.pressed.emit()
			return
		if not event.pressed or event.canceled:return
	elif not (event is InputEventMouseButton and event.device==InputEvent.DEVICE_ID_EMULATION):
		return
	for b:Button in [pack,pause,h._held,h._meal]+h._notice_buttons:
		if b.visible and b.get_global_rect().has_point(event.position):
			if event is InputEventScreenTouch:_touches[event.index]=b
			h.get_viewport().set_input_as_handled()
			return

