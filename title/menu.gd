extends Control
## The painting stays on its own canvas. Every action here is a native focusable button.
const Entry = preload("res://title/menu_button.gd")
const DISPLAY: Font = preload("res://fonts/Cinzel.ttf")
const GOLD := Color("#ffda90")
const INTRO := "A fire still burns in Haven."
signal selected(id: String)

var settings: Entry
var primary: Entry
var records: Entry
var start: Entry
var credits: Entry
var _returning := false
var _factor := 1.0
var _ratio := 1.0
var _logo := Rect2()
var _rule := 0.0
var _intro := 0.0
var _version := Vector2.ZERO
var _size := 0.0
var _portrait := false
var _display := FontVariation.new()
var _serif := SystemFont.new()
var _italic := SystemFont.new()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_display.base_font = DISPLAY
	_display.variation_embolden = 0.15
	_serif.font_names = PackedStringArray(["Georgia","Noto Serif","Times New Roman","Liberation Serif"])
	_italic.font_names = _serif.font_names
	_italic.font_italic = true

func _add(id: String, caption: String) -> Entry:
	var item := Entry.new()
	item.configure(id,caption)
	item.pressed.connect(_choose.bind(id))
	add_child(item)
	return item

func _choose(id: String) -> void:
	selected.emit(id)

func populate(resume: bool, location: String, factor: float) -> void:
	for old: Node in get_children():
		remove_child(old)
		old.queue_free()
	_factor = factor
	_returning = resume
	if resume:
		primary = _add("continue","Continue")
		primary.location = location if not location.is_empty() else "Choose a record"
		primary.accessibility_description = primary.location
		start = _add("start","New pilgrimage")
	else:
		start = _add("start","Begin pilgrimage")
		primary = start
	primary.featured = true
	records = _add("records","Records")
	settings = _add("options","Settings")
	credits = _add("credits","Credits")
	# A complete linear route remains available on keyboards and directional pads.
	for i: int in get_child_count():
		var item := get_child(i) as Entry
		var above := item.get_path_to(get_child(posmod(i-1,get_child_count())))
		var below := item.get_path_to(get_child((i+1)%get_child_count()))
		item.focus_neighbor_top = above
		item.focus_neighbor_bottom = below
		item.focus_previous = above
		item.focus_next = below
	for pair: Array in [[start,records],[settings,credits]]:
		var left: Entry = pair[0]
		var right: Entry = pair[1]
		left.focus_neighbor_right = left.get_path_to(right)
		right.focus_neighbor_left = right.get_path_to(left)

func update_notice(available: bool) -> void:
	settings.text = "Settings\nUpdate available" if available else "Settings"
	settings.tooltip_text = "A game update is available in Settings." if available else ""
	settings.accessibility_name = settings.text
	if size.x > 0.0:
		arrange(Rect2(position,size),_ratio)

func _place(item: Entry, area: Rect2, pixels: float, font: Font) -> void:
	item.typeface = font
	item.add_theme_font_size_override("font_size",roundi(pixels))
	item.custom_minimum_size = Vector2(0,ceilf(48.0*_ratio))
	item.position = area.position.round()
	item.size = area.size.round()
	item.queue_redraw()

func arrange(safe: Rect2, pixel_ratio: float) -> void:
	if not is_instance_valid(primary) or not safe.has_area():
		return
	position = safe.position
	size = safe.size
	_ratio = clampf(pixel_ratio,0.1,minf(size.y/185.0,size.x/226.0))
	_portrait = size.x < size.y*0.98
	var w := size.x
	var h := size.y
	var k := minf(w/1280.0,h/720.0)
	var compact := h/_ratio < 360.0 or w/_ratio < 580.0
	var min_label := 11.0*_ratio if compact else 13.0*_ratio
	var min_target := ceilf(48.0*_ratio)
	var col := minf(maxf(422*k,208*_ratio),w*0.76)
	var x := w*0.061
	if _portrait:
		col = w*0.80
		x = (w-col)*0.5
		k = minf(col/422.0,h/1020.0)
	var center := x+col*0.5
	var label_px := maxf(min_label,22*k*_factor)
	var footer_px := maxf(min_label,18*k*_factor)
	var primary_px := maxf(14*_ratio,29*k*_factor)
	var line_h := maxf(min_target,54*k*_factor)
	var footer_h := maxf(min_target,52*k*_factor)
	var hero_h := maxf(min_target,(100.0 if _returning else 70.0)*k*minf(_factor,1.6))
	var margin := maxf(3*_ratio,21*k)
	var end_y := h-margin-footer_h
	var links_y := minf(h*0.675-line_h*0.5,end_y-line_h-6*k)
	if _portrait:
		links_y = end_y-line_h-20*k
	var gap := minf(17*k,maxf(3*k,(links_y-hero_h)*0.08))
	var hero_y := links_y-hero_h-gap
	if hero_y < 53*k:
		# Extreme text scaling in a very short window. Preserve all physical targets.
		line_h = min_target
		footer_h = min_target
		end_y = h-3*_ratio-footer_h
		links_y = end_y-line_h-3*k
		hero_h = maxf(min_target,minf(hero_h,links_y-75*k))
		hero_y = links_y-hero_h-3*k
	var cap := hero_y if not _portrait else minf(hero_y,h*0.33)
	_rule = hero_y-minf(cap*0.225,70*k) if _returning else hero_y-minf(cap*0.35,140*k)
	_size = minf(col*0.25,cap*(0.48 if _returning else 0.43))
	_logo = Rect2(x,_rule-_size*1.27,col,_size*1.15)
	_display.spacing_glyph = roundi(_size*0.055)
	_intro = (_rule+hero_y)*0.5
	_place(primary,Rect2(x,hero_y,col,hero_h),primary_px,DISPLAY)
	if _returning:
		var links_w := minf(col,maxf(15.0*label_px,178*_ratio))
		var split := center+links_w*0.119
		var sep := maxf(7*k,3.0*_ratio)
		_place(start,Rect2(center-links_w*0.5,links_y,links_w*0.619-sep,line_h),label_px,_serif)
		_place(records,Rect2(split+sep,links_y,links_w*0.381-sep,line_h),label_px,_serif)
	else:
		_place(records,Rect2(x,links_y,col,line_h),label_px,_serif)
	var left_w := minf(col*0.56,maxf(116*k*_factor,92*_ratio))
	var right_w := minf(col-left_w-6*k,maxf(84*k*_factor,60*_ratio))
	_place(settings,Rect2(x,end_y,left_w,footer_h),footer_px,get_theme_default_font())
	_place(credits,Rect2(x+left_w+6*k,end_y,right_w,footer_h),footer_px,get_theme_default_font())
	_version = Vector2(w-maxf(12*_ratio,w*0.05),end_y+footer_h*0.5)
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(primary) or _size < 1:
		return
	var center := _logo.get_center()
	var narrow := _portrait or _logo.end.x > size.x*0.48
	if narrow:
		var edge := _logo.position.y-0.36*_size
		draw_rect(Rect2(0,edge,size.x,size.y-edge),Color("#061320d9"))
	var logo_px := Entry.fit(_display,"EDILAS",_size,_logo.size.x*0.94)
	Entry.write(self,_display,"EDILAS",center,logo_px,GOLD)
	var radius := minf(_size*0.19,(_intro-_rule)*0.68)
	var p := Vector2(center.x,_rule).round()
	for sign_x: float in [-1.0,1.0]:
		var span := _logo.size.x*0.5-radius*1.45
		var origin := p+Vector2(sign_x*radius*1.45,0)
		draw_polyline_colors(PackedVector2Array([origin,origin+Vector2(sign_x*span,0)]),
			PackedColorArray([Color(GOLD,0.88),Color(GOLD,0.04)]),1.2,true)
	draw_arc(p,radius*0.64,0,TAU,48,Color(GOLD,0.72),1.15,true)
	draw_line(p-Vector2(radius,0),p+Vector2(radius,0),GOLD,1.0,true)
	Entry.diamond(self,p,Vector2(radius*0.28,radius),GOLD,false)
	Entry.diamond(self,p,Vector2(radius*0.13,radius*0.54),GOLD,true)
	if _returning:
		var mid := Vector2((start.get_rect().end.x+records.position.x)*0.5,records.get_rect().get_center().y)
		Entry.diamond(self,mid,Vector2.ONE*maxf(_ratio*1.5,_size*0.034),GOLD,true)
	else:
		var intro_px := Entry.fit(_italic,INTRO,minf(_size*0.233*_factor,(_intro-_rule)*0.54),_logo.size.x)
		Entry.write(self,_italic,INTRO,Vector2(center.x,_intro),intro_px,Color("#f9e5c4"))
	var version := "v"+str(ProjectSettings.get_setting_with_override("application/config/version"))
	var font := get_theme_default_font()
	var room := _version.x-credits.get_rect().end.x-5.0
	if room >= 40*_ratio:
		var px := Entry.fit(font,version,maxf(11*_ratio,minf(_size*0.15*_factor,settings.size.y*0.43)),room)
		var half := font.get_string_size(version,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*0.5
		Entry.write(self,font,version,_version-Vector2(half,0),px,Color("#c5d4dc"))

