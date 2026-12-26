extends PanelContainer
## Short spoken beats over the live scene. The full entry is always available
## in the reader. Story and merchant actions still belong to the game session.
const Ink = preload("res://ui/hearth_ink.gd")
const Plate = preload("res://story/vignette.gd")
const Occupation := {
	"garrett":"Blacksmith","marcus":"Gate watch","lily":"Gardener","elena":"Healer",
	"thomas":"Mayor","harold":"Innkeeper","martha":"Merchant","silas":"Fisher",
	"rosalind":"Scholar","eldric":"Ward keeper","wanderer":"Traveller"
}
const Spoken := ["intro","rescue","ember","water","arrival","brief","found","blocked","wall",
	"spirit","martha","marcus_watch","renewal","herald","herald_down","after","verdict","pact"]
const White := Color("fff6e3")
var _layer:=Control.new()
var _who:=Label.new()
var _role:=Label.new()
var _words:=Label.new()
var _caption:=Label.new()
var _speech:=Button.new()
var _advance:=Button.new()
var _previous:=Button.new()
var _close:=Button.new()
var _journal:=Button.new()
var _note:=Label.new()
var _scroll:=ScrollContainer.new()
var _choices:=VBoxContainer.new()
var _reader:=ScrollContainer.new()
var _entry:=VBoxContainer.new()
var _pages:=PackedStringArray()
var _index:=0
var _text:=""
var _full:=""
var _topic:=""
var _scale:=1.0
var _target:=96.0
var _rule:=ColorRect.new()
var _fog:=TextureRect.new()
var _pane:=ColorRect.new()
var _screen:=Rect2()

static func accepts(route:String,data:Dictionary)->bool:
	if str(data.get("body","")).strip_edges().is_empty() or not data.has("rows"):return false
	if route.begins_with("story:"):return route.get_slice(":",1) in Spoken
	return route.begins_with("social:") and route.get_slice(":",1) in ["npc","memory","forge","errand","promise","post"]

static func build(folio:Control,data:Dictionary)->void:
	var book:=new()
	folio.book=book
	folio.add_child(book)
	book._compose(folio,data)
	folio.scroll=book._scroll
	folio.content=book._choices
	folio.footer=book._note
	folio._default_hint=folio._hint(false)
	folio.message(folio._source_receipt)
	book._note.visible=not str(folio._source_receipt).is_empty()
	book.place(folio._settings_bounds())

func _label(l:Label,parent:Control,pts:int,tint:Color,display:=false)->void:
	l.add_theme_font_size_override("font_size",pts)
	l.add_theme_color_override("font_color",tint)
	l.add_theme_color_override("font_shadow_color",Color("020a11ef"))
	l.add_theme_constant_override("shadow_offset_y",2)
	l.mouse_filter=MOUSE_FILTER_IGNORE
	if display:l.add_theme_font_override("font",Ink.DISPLAY)
	parent.add_child(l)

func _style(bg:Color,border:Color,width:int,rounding:int)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=border
	s.set_border_width_all(width)
	s.set_corner_radius_all(rounding)
	return s

func _button(b:Button,parent:Control,caption:String,glyph:String="",primary:=false,roundel:=false)->void:
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	b.mouse_filter=MOUSE_FILTER_PASS
	b.accessibility_name=caption
	var tint:=Color("302311") if primary else Ink.PEARL
	var base:=Color("ffdf99") if primary else Color("102830ed")
	var edge:=Color("fee7b2") if primary else Ink.RULE
	var rad:=72 if roundel else 10
	b.add_theme_stylebox_override("normal",_style(base,edge,2,rad))
	b.add_theme_stylebox_override("hover",_style(base.lightened(.12),Ink.PEARL,2,rad))
	b.add_theme_stylebox_override("pressed",_style(base.darkened(.16),Ink.PEARL,3,rad))
	b.add_theme_stylebox_override("focus",_style(Color.TRANSPARENT,White,3,rad))
	for k:String in ["icon_normal_color","icon_hover_color","icon_focus_color","icon_pressed_color"]:
		b.add_theme_color_override(k,tint)
	if not glyph.is_empty():
		b.icon=Ink.icon(glyph)
		b.expand_icon=true
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_constant_override("icon_max_width",roundi(_target*.36))
	parent.add_child(b)

func _action(entry:Dictionary,primary:bool,folio:Control)->Button:
	var button:=Button.new()
	var id:=str(entry.id)
	button.name="Choice%d"%(_choices.get_child_count()+1)
	button.set_meta("id",id)
	_button(button,_choices,entry.label,"",primary)
	button.accessibility_description=str(entry.get("detail",""))
	button.custom_minimum_size.y=_target
	button.pressed.connect(folio._choose.bind(id))
	button.focus_entered.connect(folio._focused.bind(id))
	var words:=VBoxContainer.new()
	words.mouse_filter=MOUSE_FILTER_IGNORE
	words.alignment=BoxContainer.ALIGNMENT_CENTER
	button.add_child(words)
	words.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	words.offset_left=14.
	words.offset_right=-14.
	words.add_theme_constant_override("separation",2)
	for part:String in ["label","detail"]:
		var text:=str(entry.get(part,"")).strip_edges()
		if text.is_empty():continue
		var label:=Label.new()
		var main:=part=="label"
		var tint:=Ink.PEARL if main else Ink.QUIET
		if primary:tint=Color("302311") if main else Color("604520")
		if not main and entry.get("risk",false):tint=Color("812717") if primary else Color("ffac99")
		_label(label,words,roundi((25. if main else 20.)*_scale),tint)
		label.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		label.text=text
	words.minimum_size_changed.connect(_fit.bind(button,words))
	_fit.call_deferred(button,words)
	return button

func _fit(button:Button,words:Control)->void:
	if is_instance_valid(button):
		button.custom_minimum_size.y=maxf(_target,words.get_combined_minimum_size().y+20.)

func _compose(f:Control,data:Dictionary)->void:
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	_scale=clampf(f.font_scale/1.5,.92,1.55)
	_target=maxf(96.,48.*f._compact_pixel_ratio)
	_full=str(data.body)
	_text=_full
	_topic=str(data.get("title",""))
	var speaker:=str(data.get("portrait",""))
	var role:=str(Occupation.get(speaker,""))
	var who:=_topic.get_slice("•",0).strip_edges()
	if str(f._last).begins_with("social:") and not role.is_empty():
		who=speaker.capitalize()
		if _text.get_slice("\n",0).contains(" hearts   ·   ") and _text.contains("\n"):
			_text=_text.substr(_text.find("\n")+1)
	elif str(f._last)=="social:post":
		who=_topic.get_slice("·",0).strip_edges()
		role=_topic.get_slice("·",1).strip_edges()
	elif str(f._last)=="story:rescue":
		who="Marcus"
	elif _topic.contains("•"):
		role=_topic.get_slice("•",1).strip_edges()
	add_child(_layer)
	_layer.mouse_filter=MOUSE_FILTER_IGNORE
	var grad:=Gradient.new()
	grad.colors=PackedColorArray([Color("040f1400"),Color("040f14eb"),Color("061219fd")])
	grad.offsets=PackedFloat32Array([0.,.31,1.])
	var tex:=GradientTexture2D.new()
	tex.gradient=grad
	tex.fill_to=Vector2.DOWN
	_fog.texture=tex
	_fog.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_fog.mouse_filter=MOUSE_FILTER_IGNORE
	_layer.add_child(_fog)
	_speech.name="Speech"
	for state:String in ["normal","hover","pressed","focus"]:
		_speech.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	_speech.focus_mode=FOCUS_NONE
	_speech.pressed.connect(next_page)
	_layer.add_child(_speech)
	_label(_who,_layer,roundi(41.*_scale),Ink.PEARL,true)
	_who.name="Speaker"
	_who.text=who
	_who.clip_text=true
	_who.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_label(_role,_layer,roundi(18.*_scale),Ink.GOLD)
	_role.text=role.to_upper()
	_role.clip_text=true
	_role.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_rule.color=Ink.RULE
	_rule.mouse_filter=MOUSE_FILTER_IGNORE
	_layer.add_child(_rule)
	_label(_words,_layer,roundi(31.*_scale),White)
	_words.name="SpeechText"
	var serif:=SystemFont.new()
	serif.font_names=PackedStringArray(["Georgia","Noto Serif","Times New Roman","serif"])
	_words.add_theme_font_override("font",serif)
	_words.add_theme_constant_override("line_spacing",5)
	_words.clip_text=true
	_label(_caption,_layer,roundi(18.*_scale),Ink.GOLD)
	_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_scroll.name="Replies"
	_scroll.follow_focus=true
	_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	_layer.add_child(_scroll)
	_choices.size_flags_horizontal=SIZE_EXPAND_FILL
	_choices.add_theme_constant_override("separation",10)
	_scroll.add_child(_choices)
	for entry:Dictionary in data.rows:
		f.rows.append(_action(entry,f.rows.is_empty(),f))
	_button(_advance,_layer,"Continue","arrow",true)
	_advance.name="Continue"
	_advance.text="Continue"
	_advance.icon_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	for state:String in ["normal","hover","pressed","focus"]:
		_advance.get_theme_stylebox(state).content_margin_right=14.
		_advance.get_theme_stylebox(state).content_margin_left=14.
	_advance.add_theme_constant_override("h_separation",10)
	_advance.add_theme_constant_override("icon_max_width",27)
	_advance.add_theme_font_size_override("font_size",roundi(25.*_scale))
	for color:String in ["font_color","font_pressed_color","font_focus_color","font_hover_color"]:
		_advance.add_theme_color_override(color,Color("302311"))
	_advance.pressed.connect(next_page)
	_button(_previous,_layer,"Previous page","back")
	_previous.name="Previous"
	_previous.pressed.connect(_prev)
	_pane.color=Color("05141bf7")
	_layer.add_child(_pane)
	_reader.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	_layer.add_child(_reader)
	_entry.size_flags_horizontal=SIZE_EXPAND_FILL
	_entry.add_theme_constant_override("separation",20)
	_reader.add_child(_entry)
	var heading:=Label.new()
	_label(heading,_entry,roundi(33.*_scale),Ink.GOLD,true)
	heading.text=_topic
	heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if data.has("vignette"):
		var plate:=Plate.new()
		plate.setup(str(data.vignette),f.reduced)
		_entry.add_child(plate)
	var text:=Label.new()
	_label(text,_entry,roundi(29.*_scale),White)
	text.text=_full
	text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_reader.hide()
	_pane.hide()
	_button(_journal,_layer,"Read the full entry","journal",false,true)
	_journal.name="Entry"
	_journal.pressed.connect(_read)
	_button(_close,_layer,"Back","close",false,true)
	_close.name="Back"
	_close.pressed.connect(_dismiss.bind(f))
	_label(_note,_layer,roundi(20.*_scale),Ink.PEARL)
	_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_note.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_note.max_lines_visible=3
	_note.add_theme_stylebox_override("normal",_style(Color("06141de7"),Ink.RULE,1,8))
	_note.minimum_size_changed.connect(_receipt_changed)

func _receipt_changed()->void:
	var f:=get_parent_control()
	if f!=null:
		_note.visible=not _reader.visible and _note.text!="" and _note.text not in [f._hint(false),f._hint(true)]

func _dismiss(f:Control)->void:
	if _reader.visible:_read()
	else:f._back()

func _read()->void:
	_reader.visible=not _reader.visible
	_pane.visible=_reader.visible
	_receipt_changed()
	_journal.visible=not _reader.visible
	if _reader.visible:
		_reader.scroll_vertical=0
		_close.grab_focus()
	else:_refresh()

func pages_left()->int:
	return maxi(0,_pages.size()-1-_index)

func next_page()->void:
	if not _reader.visible and pages_left()>0:
		_index+=1
		_refresh()

func _prev()->void:
	if not _reader.visible and _index>0:
		_index-=1
		_refresh()

func handle(event:InputEvent)->bool:
	if _reader.visible:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ed_pause"):
			_read()
		elif event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up"):
			_reader.scroll_vertical+=roundi(_reader.size.y*.53)*(1 if event.is_action_pressed("ui_down") else -1)
		elif event.is_action_pressed("ui_accept"):
			_read()
		elif event is InputEventKey or event is InputEventJoypadButton:
			return true
		else:return false
		return true
	if event.is_action_pressed("ui_left") and _index>0:
		_prev()
		return true
	if event.is_action_pressed("ui_right") and pages_left()>0:
		next_page()
		return true
	if event is InputEventKey and pages_left()>0 and event.keycode in range(KEY_1,KEY_9+1):return true
	return false

func _refresh()->void:
	var done:=pages_left()==0
	_words.text=_pages[_index] if not _pages.is_empty() else ""
	_speech.accessibility_name=_who.text+". "+_words.text
	_speech.disabled=done
	_caption.visible=_pages.size()>1
	_caption.text="%d / %d"%[_index+1,_pages.size()]
	_advance.visible=not done
	_previous.visible=_index>0 and not done
	_scroll.visible=done
	var spare:=_target+10. if _previous.visible else 0.
	_advance.position=_previous.position+Vector2(spare,0)
	_advance.size=Vector2(_scroll.size.x-spare,_target)
	if _reader.visible:return
	var active:=_advance if not done else _choices.get_child(0) as Button if _choices.get_child_count() else _close
	active.grab_focus()

func _paginate(width:float)->void:
	_pages.clear()
	var font:=_words.get_theme_font("font")
	var pt:=_words.get_theme_font_size("font_size")
	for paragraph:String in _text.split("\n",false):
		var lines:=PackedStringArray()
		var line:=""
		for word:String in paragraph.split(" ",false):
			var test:=word if line.is_empty() else line+" "+word
			if font.get_string_size(test,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>width:
				if line:lines.append(line)
				line=""
				for ch:String in word:
					if font.get_string_size(line+ch,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>width and line:
						lines.append(line)
						line=""
					line+=ch
			else:line=test
		if line:lines.append(line)
		var i:=0
		while i<lines.size():
			var line1:=lines[i]
			i+=1
			if i==lines.size():
				_pages.append(line1)
				continue
			# On a long speech, prefer a pause where the speaker finishes a
			# thought. Never drop words on the far side of the page break.
			var line2:=lines[i]
			if i+1<lines.size():
				var pause:=-1
				for punctuation:String in [". ","? ","! ",".” ","?” ","!” "]:
					var point:=line2.rfind(punctuation)
					if point>=0:pause=maxi(pause,point+punctuation.length()-1)
				if pause>0:
					line2=line2.left(pause)
					var rest:=lines[i].substr(pause+1)
					for j in range(i+1,lines.size()):rest+=" "+lines[j]
					lines.resize(i+1)
					var fresh:=""
					for word:String in rest.split(" ",false):
						var part:=word if fresh.is_empty() else fresh+" "+word
						if not fresh.is_empty() and font.get_string_size(part,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>width:
							lines.append(fresh)
							fresh=word
						else:fresh=part
					if fresh:lines.append(fresh)
			_pages.append(line1+"\n"+line2)
			i+=1
	_index=clampi(_index,0,maxi(0,_pages.size()-1))

func scene_center()->Vector2:
	return Vector2(_screen.get_center().x,(_screen.position.y+position.y)*.5)

func place(bounds:Rect2)->void:
	if bounds.size.x<=0 or bounds.size.y<=0:return
	_screen=bounds
	var w:=bounds.size.x
	var h:=bounds.size.y
	var inset:=roundf(w*.055)
	var narrow:=w<h*.92
	var left:=roundf(w*.53) if not narrow else w-2.*inset
	var right:=inset if narrow else roundf(inset+left+w*.044)
	var reply_h:=minf(h*.41,2.*_target+12.)
	var name_h:=_who.get_minimum_size().y+6.
	var lines_h:=2.*_words.get_theme_font("font").get_height(_words.get_theme_font_size("font_size"))+12.
	var text_h:=name_h+lines_h+32.
	var height:=minf(h*.89,(text_h+reply_h+22. if narrow else maxf(text_h,reply_h))+34.)
	position=bounds.position+Vector2(0,h-height)
	size=Vector2(w,height)
	_fog.position=Vector2(-position.x,-52)
	_fog.size=Vector2(get_parent_control().size.x,height+52.+get_parent_control().size.y-bounds.end.y)
	var top:=maxf(0.,(height-text_h)*.5) if not narrow else 7.
	_who.position=Vector2(inset,top)
	var who_w:=_who.get_theme_font("font").get_string_size(_who.text,HORIZONTAL_ALIGNMENT_LEFT,-1,_who.get_theme_font_size("font_size")).x
	_who.size=Vector2(minf(ceilf(who_w)+6.,left),name_h)
	_role.position=Vector2(_who.position.x+_who.size.x+13.,top+name_h*.28)
	_role.size=Vector2(maxf(0.,inset+left-_role.position.x),name_h*.5)
	var rule_start:=_role.position.x+_role.get_theme_font("font").get_string_size(_role.text,HORIZONTAL_ALIGNMENT_LEFT,-1,_role.get_theme_font_size("font_size")).x+22.
	_rule.position=Vector2(rule_start,top+name_h*.54)
	_rule.size=Vector2(maxf(0.,inset+left-rule_start),1.)
	_words.position=Vector2(inset,top+name_h)
	_words.size=Vector2(left,lines_h)
	_speech.position=Vector2(inset,top)
	_speech.size=Vector2(left,text_h)
	_caption.position=Vector2(inset,top+name_h+lines_h)
	_caption.size=Vector2(left,30.)
	var action_top:=height-reply_h-14. if narrow else (height-reply_h)*.5
	_scroll.position=Vector2(right,action_top)
	_scroll.size=Vector2(w-right-inset,reply_h)
	_previous.position=Vector2(right,action_top+reply_h*.5-_target*.5)
	_previous.size=Vector2.ONE*_target
	var top_edge:=Vector2(w-inset-_target,bounds.position.y-position.y+16.)
	_close.position=top_edge
	_close.size=Vector2.ONE*_target
	_journal.position=top_edge-Vector2(_target+12.,0)
	_journal.size=_close.size
	_pane.position=bounds.position-position
	_pane.size=bounds.size
	var gap:=minf(w*.08,104.)
	_reader.position=_pane.position+Vector2(gap,48.)
	_reader.size=Vector2(w-2.*gap-_target,h-96.)
	_note.position=Vector2(inset,top_edge.y+8.)
	_note.size=Vector2(w-2.*inset-2.*_target-30.,80.)
	_paginate(left-5.)
	_refresh()
