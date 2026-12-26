extends RefCounted
## Touch pause owns one scroll so access, controller focus and touch all
## operate on the same buttons. More advances to the second section.
const Ink = preload("res://ui/hearth_ink.gd")
const SHORTCUTS := [
	["go:craft:bag","Pack","bag"],
	["go:story:journal","Journal","journal"],
	["do:map","Map","map"],
	["touch_layout","Touch controls","sliders"],
]
const SYMBOLS := {
	"save":"save", "page:settings":"settings", "go:root:wayglass":"pin",
	"page:systems":"mark", "go:beyond:chronicle":"journal", "page:quit":"door",
	"page:branch":"plus", "page:withdraw":"back", "go:root:link":"chat",
	"do:leave":"back", "local_ally":"chat", "page:guide":"journal"
}

class Choice extends Button:
	var symbol := ""
	var unit := 1.0
	var resume := false
	var title := Label.new()

	func _init() -> void:
		flat = true
		mouse_filter = Control.MOUSE_FILTER_PASS
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		title.mouse_filter=Control.MOUSE_FILTER_IGNORE
		title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		add_child(title)
		title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for kind in ["normal","hover","pressed","hover_pressed","focus","disabled"]:
			add_theme_stylebox_override(kind,StyleBoxEmpty.new())

	func fit(width:float,u:float,pts:int,height:float) -> void:
		unit=u
		title.add_theme_font_size_override("font_size",pts)
		title.add_theme_color_override("font_color",Color("281d10") if resume else Ink.PEARL)
		var font:=title.get_theme_font("font")
		var before:=78.0*u
		if resume:
			before=maxf(65.0*u,(width-font.get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pts).x+45.0*u)*.5)
		title.offset_left=before
		title.offset_right=(-13.0 if resume else -50.0)*u
		var usable:=maxf(1.,width-before+title.offset_right-4.)
		var lines:=font.get_multiline_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,usable,pts).y
		custom_minimum_size.y=ceilf(maxf(height,lines+23.*u))
		queue_redraw()

	func _draw() -> void:
		var mid:=size.y*.5
		var held:=is_pressed()
		var hover:=is_hovered()
		if resume:
			var x:=size.x
			var y:=size.y
			# Cut corners, pale gold at the centre and a recessed rim.
			var points:=PackedVector2Array([Vector2(0,15*unit),Vector2(10*unit,5*unit),
				Vector2(x/2,5*unit),Vector2(x-10*unit,5*unit),Vector2(x,15*unit),
				Vector2(x,y-15*unit),Vector2(x-10*unit,y-5*unit),Vector2(x/2,y-5*unit),
				Vector2(10*unit,y-5*unit),Vector2(0,y-15*unit)])
			var colors:=PackedColorArray()
			for p in points:
				var tint:=Color("ffd98a").lerp(Color("eabd71"),p.x/x)
				tint=tint.lerp(Color("ffedb8"),1.-absf(p.x/x*2.-1.))
				colors.append(tint.darkened(.18) if held else tint)
			draw_polygon(points,colors)
			for n in points.size():
				var p:=points[n]
				points[n]=p+Vector2(signf(x*.5-p.x),signf(y*.5-p.y))*4.0*unit
			points.append(points[0])
			draw_polyline(points,Color("#86552661"),1.5*unit,true)
			Ink.draw(self,"arrow",Rect2(title.offset_left-51*unit,mid-18*unit,36*unit,36*unit),Color("50351b"))
		else:
			if held or hover or has_focus():
				draw_rect(Rect2(Vector2.ZERO,size),Color(1,.83,.47,.14 if held else .07))
			draw_line(Vector2(0,size.y-1),Vector2(size.x,size.y-1),Color("#eccb813c"),1.)
			Ink.draw(self,symbol,Rect2(19*unit,mid-18*unit,36*unit,36*unit),Ink.GOLD)
			Ink.draw(self,"right",Rect2(size.x-45*unit,mid-12*unit,24*unit,24*unit),Ink.ICON)
		if has_focus() and not Input.get_connected_joypads().is_empty():
			draw_rect(Rect2(Vector2.ZERO,size).grow(-2),Ink.PEARL,false,2.0,true)

class Sheet extends PanelContainer:
	var page:Control
	var layer:=Control.new()
	var resume:Choice
	var main_count:=0
	var more:=Button.new()
	var back:=Button.new()
	var heading:=Label.new()
	var location:=Label.new()
	var chapter:=Label.new()
	var edge:=0.
	var line_y:=0.
	var unit:=1.
	var extra_start:=0.

	func start(folio:Control,data:Dictionary)->void:
		page=folio
		name="HearthPause"
		add_theme_stylebox_override("panel",StyleBoxEmpty.new())
		add_child(layer)
		layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		page.scroll=ScrollContainer.new()
		var sc:ScrollContainer=page.scroll
		sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		sc.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER
		sc.follow_focus=true
		sc.scroll_deadzone=10
		layer.add_child(sc)
		var box:=VBoxContainer.new()
		box.add_theme_constant_override("separation",0)
		box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		sc.add_child(box)
		page.content=box
		var minute:int=posmod(int(data.get("hearth_minute",0)),1440)
		var place:=str(data.get("hearth_place","Haven"))
		if place.is_empty():place="Haven"
		location.text="%s   /   DAY %d   ·   %02d:%02d" % [place.to_upper(),data.get("hearth_day",1),floori(minute/60.),minute%60]
		location.add_theme_color_override("font_color",Ink.GOLD)
		location.clip_text=true
		location.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		heading.text="Paused"
		heading.add_theme_font_override("font",Ink.DISPLAY)
		heading.add_theme_color_override("font_color",Color("ffefc7"))
		heading.clip_text=true
		for label:Label in [heading,location]:
			label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			label.mouse_filter=Control.MOUSE_FILTER_IGNORE
			layer.add_child(label)
		resume=_add("close","Resume","arrow",true)
		var arena:=bool(data.get("hearth_arena",false))
		if not arena:
			for item:Array in SHORTCUTS:
				_add(item[0],item[1],item[2])
		main_count=page.rows.size()
		var summary:=str(data.get("body","")).strip_edges()
		# The day is already in the header. Keep the imported-branch warning.
		var lines:=summary.split("\n")
		var facts:=lines[0].split("•") if lines.size() else PackedStringArray()
		if facts.size()==4 and data.has("hearth_day"):
			lines[0]="%s   ·   %s   ·   %s"%[facts[0].strip_edges(),facts[1].strip_edges(),facts[3].strip_edges()]
			summary="\n".join(lines)
		chapter.text=summary
		chapter.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		chapter.add_theme_color_override("font_color",Ink.GOLD)
		chapter.mouse_filter=Control.MOUSE_FILTER_IGNORE
		box.add_child(chapter)
		var ids:Dictionary={}
		for b:Button in page.rows:ids[b.get_meta("id")]=true
		for row:Dictionary in data.get("rows",[]):
			var id:String=row.id
			if ids.has(id):continue
			ids[id]=true
			var button:=_add(id,str(row.label),SYMBOLS.get(id,"right"))
			button.accessibility_description=str(row.get("detail",""))
			button.tooltip_text=button.accessibility_description
			button.disabled=row.get("busy",false)
		var note:=Label.new()
		note.name="Receipt"
		note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		note.add_theme_color_override("font_color",Ink.PEARL)
		note.add_theme_stylebox_override("normal",_plate(Color("#091a22f2"),8,14))
		note.mouse_filter=Control.MOUSE_FILTER_IGNORE
		note.max_lines_visible=5
		layer.add_child(note)
		page.footer=note
		page._default_hint=""
		note.text=page._source_receipt
		note.minimum_size_changed.connect(_note_layout)
		_corner(back,"Back","close","Resume")
		back.pressed.connect(page._back)
		_corner(more,"More","more","More options")
		more.text="More"
		more.visible=not arena and page.rows.size()>main_count
		more.pressed.connect(_flip)
		sc.get_v_scroll_bar().value_changed.connect(_change)
		var prior:Button=back
		for button:Button in page.rows:
			button.focus_neighbor_top=button.get_path_to(prior)
			prior.focus_neighbor_bottom=prior.get_path_to(button)
			prior=button
		back.focus_neighbor_top=back.get_path_to(prior)
		prior.focus_neighbor_bottom=prior.get_path_to(back)
		var initial:=resume
		for button:Choice in page.rows:
			if button.get_meta("id")==page._focus_id and not button.disabled:initial=button
		place_hearth()
		page._setup_focus.call_deferred(page._serial,initial,0,initial!=resume)

	func _add(id:String,label:String,symbol:String,gold:=false)->Choice:
		var b:=Choice.new()
		b.title.text=label
		b.symbol=symbol
		b.resume=gold
		b.set_meta("id",id)
		b.accessibility_name=label
		b.name="Choice%d"%(page.rows.size()+1)
		b.pressed.connect(page._choose.bind(id))
		b.focus_entered.connect(page._focused.bind(id))
		page.content.add_child(b)
		page.rows.append(b)
		return b

	func _plate(color:Color,r:int,pad:int=0)->StyleBoxFlat:
		var style:=StyleBoxFlat.new()
		style.bg_color=color
		style.border_color=Ink.RULE
		style.set_border_width_all(1)
		style.set_corner_radius_all(r)
		style.set_content_margin_all(pad)
		return style

	func _corner(button:Button,id:String,symbol:String,label:String)->void:
		button.name=id
		button.icon=Ink.icon(symbol)
		button.expand_icon=true
		if button==back:button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		button.accessibility_name=label
		button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		button.add_theme_color_override("icon_normal_color",Ink.ICON)
		button.add_theme_color_override("font_color",Ink.PEARL)
		for kind:String in ["normal","hover","pressed","focus"]:
			button.add_theme_stylebox_override(kind,_plate(Color("#071a25dc") if kind=="normal" else Color("#1c3d45ef"),80,0))
		layer.add_child(button)

	func _flip()->void:
		if page.scroll.scroll_vertical>=extra_start:
			resume.grab_focus()
			page.scroll.scroll_vertical=0
		else:
			page.rows[main_count].grab_focus()
			page.scroll.scroll_vertical=roundi(chapter.position.y)
		_change(page.scroll.scroll_vertical)

	func _change(y:float)->void:
		if extra_start<=0.:return
		var second:=y>=extra_start
		more.text="Main" if second else "More"
		more.icon=Ink.icon("back" if second else "more")
		more.accessibility_name="Main choices" if second else "More options"

	func _note_layout()->void:
		if not is_inside_tree() or page.book!=self or not is_instance_valid(page.footer):return
		var note:Label=page.footer
		note.visible=not note.text.is_empty()
		if not note.visible:return
		var rect:Rect2=page._settings_bounds()
		var w:=minf(rect.size.x*.56,550.*unit)
		note.size=Vector2(w,0)
		note.position=rect.end-Vector2(w+24.*unit,note.size.y+24.*unit)

	func place_hearth()->void:
		if not is_inside_tree() or page.book!=self or not is_instance_valid(page.content):return
		var safe:Rect2=page._settings_bounds()
		if not safe.has_area():return
		unit=clampf(minf(safe.size.x/940.,safe.size.y/720.),.5,1.6)
		var factor:=maxf(1.,float(page._source_factor))
		var target:=maxf(page._record_target(),96.*unit)
		var inset:=safe.size.x*.05
		var x:=safe.position.x+inset
		var available:=safe.size.x-2.*inset
		var width:=minf(available,maxf(430.*unit,safe.size.x*.34)*minf(factor,1.5))
		if safe.size.x<safe.size.y:width=available
		edge=x+width
		var top:=safe.position.y
		var diameter:=maxf(74.*unit,page._record_target())
		var corner:=safe.end.x-30.*unit
		back.add_theme_constant_override("icon_max_width",roundi(36.*unit))
		back.size=Vector2.ONE*diameter
		back.position=Vector2(corner-diameter,top+21.*unit)
		for kind:String in ["normal","hover","pressed","focus"]:
			var style:=more.get_theme_stylebox(kind)
			style.content_margin_left=16.*unit
			style.content_margin_right=12.*unit
		more.add_theme_constant_override("icon_max_width",roundi(30.*unit))
		more.add_theme_font_size_override("font_size",roundi(23.*unit*minf(factor,1.4)))
		more.size=Vector2(163.*unit*minf(factor,1.3),diameter)
		more.position=back.position-Vector2(more.size.x+15.*unit,0.)
		var left_limit:=more.position.x-12.*unit if more.visible else back.position.x-12.*unit
		var header_w:=minf(width,left_limit-x)
		var stacked:=header_w<300.*unit
		var header_y:=top+(diameter+34.*unit if stacked else 39.*unit)
		if stacked:header_w=width
		location.add_theme_font_size_override("font_size",roundi(19.*unit*minf(1.4,factor)))
		location.position=Vector2(x,header_y)
		location.size=Vector2(header_w,37.*unit)
		line_y=location.position.y+location.size.y*.5
		heading.add_theme_font_size_override("font_size",roundi(57.*unit*minf(1.1,factor)))
		heading.position=location.position+Vector2(0,40.*unit)
		heading.size=Vector2(header_w,88.*unit)
		var list_y:=header_y+141.*unit
		var h:=safe.end.y-list_y-39.*unit
		page.scroll.position=Vector2(x,list_y)
		page.scroll.size=Vector2(width,maxf(1.,h))
		var row_h:=maxf(target,h/5.06)
		var pts:=maxi(14,roundi(28.*unit*factor))
		for b:Choice in page.rows:b.fit(width,unit,pts,row_h)
		chapter.add_theme_font_size_override("font_size",maxi(13,roundi(20.*unit*factor)))
		chapter.custom_minimum_size.y=target*.8
		chapter.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		chapter.visible=not chapter.text.is_empty() and not bool(page._source_data.get("hearth_arena",false))
		extra_start=target*2.
		page.footer.add_theme_font_size_override("font_size",maxi(14,roundi(24.*unit*factor)))
		_note_layout()
		queue_redraw()

	func _draw()->void:
		if edge<=0.:return
		var end:=minf(size.x,edge+minf(size.x-edge,155.*unit))
		_fade(0.,edge*.69,Color("#040e17fc"),Color("#091921f8"))
		_fade(edge*.69,edge,Color("#091921f8"),Color("#07151bc7"))
		_fade(edge,end,Color("#07151bc7"),Color("#07151b00"))
		draw_polygon(PackedVector2Array([Vector2(0,size.y*.76),Vector2(size.x,size.y*.76),size,Vector2(0,size.y)]),
			PackedColorArray([Color("#07161d00"),Color("#07161d00"),Color("#07161dce"),Color("#07161dce")]))
		var font:=location.get_theme_font("font")
		var len:=font.get_string_size(location.text,HORIZONTAL_ALIGNMENT_LEFT,-1,location.get_theme_font_size("font_size")).x
		var line_x:=location.position.x+len+18.*unit
		if line_x<edge:draw_line(Vector2(line_x,line_y),Vector2(edge,line_y),Ink.RULE,1.)

	func _fade(x1:float,x2:float,c1:Color,c2:Color)->void:
		if x2<=x1:return
		draw_polygon(PackedVector2Array([Vector2(x1,0),Vector2(x2,0),Vector2(x2,size.y),Vector2(x1,size.y)]),PackedColorArray([c1,c2,c2,c1]))

static func build(folio:Control,data:Dictionary)->void:
	var panel:=Sheet.new()
	folio.book=panel
	folio.add_child(panel)
	panel.start(folio,data)
