extends Control
## Edits are local to the sheet until Apply. The preview shares the game pad's
## drawing routines, but it never emits movement, camera or combat input.
signal applied(left:bool,size_percent:int,opacity:int)
signal cancelled

const Ink = preload("res://ui/hearth_ink.gd")
const Touch = preload("res://ui/touch.gd")
const FieldPad = preload("res://ui/field_pad.gd")
const TITLES := {
	"close":"Cancel changes","left":"Left","right":"Right",
	"size_less":"Decrease button size","size_more":"Increase button size",
	"fade_less":"Decrease opacity","fade_more":"Increase opacity",
	"reset":"Reset","apply":"Apply"
}
const RULE := Color("fdcd8048")
var _pad := FieldPad.new()
var _left := false
var _percent := 100
var _opacity := 100
var _text_scale := 1.0
var _keys := {}
var _area := Rect2()
var _sheet := Rect2()
var _preview := Rect2()
var _stack := false
var _u := 1.0

func _ready()->void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var empty:=StyleBoxEmpty.new()
	for key:String in TITLES:
		var b:=Button.new()
		b.name=key
		b.accessibility_name=TITLES[key]
		b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		b.focus_mode=Control.FOCUS_ALL
		for style in ["normal","hover","pressed","disabled","focus"]:
			b.add_theme_stylebox_override(style,empty)
		b.pressed.connect(_choose.bind(key))
		for event:Signal in [b.button_down,b.button_up,b.mouse_entered,b.mouse_exited,b.focus_entered,b.focus_exited]:
			event.connect(queue_redraw)
		add_child(b)
		_keys[key]=b
	resized.connect(_refresh)

func open_layout(left:bool,size_percent:int,opacity:int,scale_factor:float)->void:
	_left=left
	_percent=clampi(snappedi(size_percent,5),95,120)
	_opacity=clampi(snappedi(opacity,5),55,100)
	_text_scale=clampf(scale_factor,1.0,2.0)
	show()
	_refresh()

func cancel()->void:
	if visible:
		hide()
		cancelled.emit()

func _input(e:InputEvent)->void:
	if not is_visible_in_tree():return
	if e.is_action_pressed("ui_cancel") or (InputMap.has_action("ed_pause") and e.is_action_pressed("ed_pause")):
		get_viewport().set_input_as_handled()
		cancel()

func _choose(key:String)->void:
	if not visible:return
	match key:
		"close":
			cancel()
			return
		"apply":
			hide()
			applied.emit(_left,_percent,_opacity)
			return
		"reset":
			_left=false
			_percent=100
			_opacity=100
		"left","right":_left=key=="left"
		"size_less":_percent=maxi(95,_percent-5)
		"size_more":_percent=mini(120,_percent+5)
		"fade_less":_opacity=maxi(55,_opacity-5)
		"fade_more":_opacity=mini(100,_opacity+5)
	_refresh()

func _refresh()->void:
	if is_visible_in_tree() and not _keys.is_empty():layout_for(Touch.safe_bounds(size))

func _process(_delta:float)->void:
	# A cutout or a folding hinge can change without a canvas resize.
	if visible and OS.has_feature("mobile") and Touch.safe_bounds(size)!=_area:_refresh()

func _move(key:String,x:float,y:float,w:float,h:float)->void:
	var b:Button=_keys[key]
	var p:=_sheet.position+Vector2(x,y)*_u
	b.position=p.round()
	b.size=(p+Vector2(w,h)*_u).round()-b.position

func layout_for(bounds:Rect2)->void:
	_area=bounds
	_stack=bounds.size.x<bounds.size.y*1.08
	_u=minf(bounds.size.x/(600. if _stack else 1100.),bounds.size.y/(1120. if _stack else 720.))
	if _u<=0.:return
	var w:=clampf(bounds.size.x*.40/_u,510.,650.)
	if _stack:w=minf(650.,bounds.size.x*.89/_u)
	elif _text_scale>1.0:w=minf(w+(_text_scale-1.)*110.,bounds.size.x*.90/_u-444.)
	var margin:=bounds.size.x*.05
	_sheet.size=Vector2(w,638)*_u
	var edge:=bounds.position.x+margin
	if _left:edge=bounds.end.x-margin-_sheet.size.x
	_sheet.position=Vector2(edge,bounds.get_center().y-_sheet.size.y*.5)
	_preview.size=Vector2(424.,376.)*_u
	_preview.position=Vector2(bounds.end.x-margin-_preview.size.x,_sheet.end.y-_preview.size.y-28.*_u)
	if _left:_preview.position.x=bounds.position.x+margin
	if _stack:
		_sheet.position=bounds.get_center()-Vector2(_sheet.size.x*.5,107.*_u)
		_preview.position=Vector2(bounds.get_center().x-_preview.size.x*.5,_sheet.position.y-_preview.size.y-14.*_u)
	_move("close",w-96.,0,96,96)
	_move("left",w-244.,102,120,96)
	_move("right",w-120.,102,120,96)
	for i in 2:
		var part:="size" if i==0 else "fade"
		var value:=_percent if i==0 else _opacity
		var y:=211.+109.*i
		_move(part+"_less",w-276.,y,96,96)
		_move(part+"_more",w-96.,y,96,96)
		for key:String in [part+"_less",part+"_more"]:
			_keys[key].accessibility_name="%s, %d%%" % [TITLES[key],value]
	_keys.size_less.disabled=_percent<=95
	_keys.size_more.disabled=_percent>=120
	_keys.fade_less.disabled=_opacity<=55
	_keys.fade_more.disabled=_opacity>=100
	_keys.left.accessibility_name="Left action hand"+(", selected" if _left else "")
	_keys.right.accessibility_name="Right action hand"+("" if _left else ", selected")
	_move("reset",0,526,(w-17)*.5,96)
	_move("apply",(w+17)*.5,526,(w-17)*.5,96)
	queue_redraw()

func _label(words:String,r:Rect2,pt:float,color:Color,center:=false,display:=false)->void:
	var font:Font=Ink.DISPLAY if display else get_theme_default_font()
	var n:=maxi(1,roundi(pt*_u*_text_scale))
	while n>1 and (font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x>r.size.x or font.get_height(n)>r.size.y):
		n-=1
	var baseline:=(r.get_center().y+font.get_ascent(n)-font.get_height(n)*.5)
	var at:=Vector2(r.position.x,baseline).round()
	var align:=HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(font,at,words,align,r.size.x,n,color)

func _band(r:Rect2,a:Color,b:Color,vertical:=false)->void:
	var points:=PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)])
	var colors:=PackedColorArray([a,a,b,b] if vertical else [a,b,b,a])
	draw_polygon(points,colors)

func _shade()->void:
	var a:=Color("071621fe")
	var b:=Color("081921ed")
	var c:=Color("0a172050")
	if _stack:
		var top:=_sheet.position.y
		_band(Rect2(0,0,size.x,top),c,b,true)
		_band(Rect2(0,top,size.x,size.y-top),b,a,true)
		return
	var edge:=_sheet.position.x if _left else _sheet.end.x
	var span:=minf(290.*_u,size.x*.25)
	if _left:
		_band(Rect2(0,0,edge-span,size.y),c,c)
		_band(Rect2(edge-span,0,span,size.y),c,b)
		_band(Rect2(edge,0,size.x-edge,size.y),b,a)
	else:
		_band(Rect2(0,0,edge,size.y),a,b)
		_band(Rect2(edge,0,span,size.y),b,c)
		_band(Rect2(edge+span,0,size.x-edge-span,size.y),c,c)

func _action(r:Rect2,gold:bool)->void:
	var rect:=r.grow_individual(-2*_u,-5*_u,-2*_u,-5*_u)
	var start:=rect.position
	var end:=rect.end
	var dy:=Vector2.DOWN*10*_u
	var dx:=Vector2.RIGHT*10*_u
	var tr:=Vector2(end.x,start.y)
	var bl:=Vector2(start.x,end.y)
	var p:=PackedVector2Array([start+dx,tr-dx,tr+dy,end-dy,end-dx,bl+dx,bl-dy,start+dy])
	var a:=Color("ffda89") if gold else Color("163238")
	var b:=Color("efbf70") if gold else Color("10232b")
	draw_polygon(p,PackedColorArray([a,b,b,b,b,a,a,a]))
	p.append(p[0])
	draw_polyline(p,Color("ffe9bb") if gold else Ink.RULE,maxf(1.,1.5*_u),true)

func _draw()->void:
	if _u<=0.0 or not _sheet.has_area():return
	_shade()
	var start:=_sheet.position
	var width:=_sheet.size.x
	var w:=width/_u
	_label("Touch controls",Rect2(start,Vector2(width-102*_u,96*_u)),37,Ink.PEARL,false,true)
	for i in 3:
		var row:=start+Vector2(0,96+i*109)*_u
		draw_line(row,row+Vector2.RIGHT*width,RULE,maxf(1.,_u))
		var title:String=["Action hand","Button size","Opacity"][i]
		_label(title,Rect2(row,Vector2(w-277.,103.)*_u),25,Ink.PEARL)
		if i>0:
			var n:=_percent if i==1 else _opacity
			_label(str(n)+"%",Rect2(row+Vector2(w-180.,0)*_u,Vector2(84,103)*_u),25,Ink.PEARL,true)
	for i in 2:
		var tip:="Drag open space to look around." if i==0 else "Pinch to zoom. The stick only moves you."
		_label(tip,Rect2(start+Vector2(0,435+i*39)*_u,Vector2(w,38)*_u),23,Color("d4dedb"))
	for key:String in _keys:
		var b:Button=_keys[key]
		var r:=b.get_rect()
		var chosen:=(_left and key=="left") or (not _left and key=="right")
		var tint:=Ink.PEARL if not b.disabled else Color("b9c4c195")
		match key:
			"reset","apply":
				_action(r,key=="apply")
				_label(TITLES[key],r.grow(-9*_u),26,Color("281d10") if key=="apply" else tint,true)
			"left","right":
				if chosen:
					_band(r,Color("ffdb8000"),Color("ffdb8028"),true)
					draw_line(Vector2(r.position.x,r.end.y),r.end,Ink.GOLD,3.*_u)
				_label(TITLES[key],r.grow(-4*_u),24,Ink.GOLD if chosen else Ink.QUIET,true)
			_:
				var radius:=(38. if key=="close" else 30.)*_u
				var center:=r.get_center()
				draw_circle(center,radius,Color("102a32dd"))
				draw_circle(center,radius,Ink.RULE,false,maxf(1.,1.5*_u),true)
				draw_circle(center,radius-4*_u,Color("f8d88d36"),false,maxf(1.,_u),true)
				var id:="close" if key=="close" else "minus" if key.ends_with("_less") else "plus"
				Ink.glyph(self,id,center,(39. if key=="close" else 30.)*_u,tint)
		if b.button_pressed:draw_rect(r,Color("ffffff22"))
		elif b.has_focus() and not b.disabled:draw_rect(r.grow(-2*_u),Ink.GOLD,false,1.6*_u,true)
	var heading:=_preview.position+Vector2(0,-93 if not _stack else -41)*_u
	_label("P R E V I E W",Rect2(heading,Vector2(_preview.size.x,38*_u)),19,Ink.PEARL,true)
	_pad.preview(self,_preview,_left,_percent,_opacity)
