extends PanelContainer
## A live inventory grid and a single inspector. Choosing a stack never spends it.
signal action(id: String)
signal category(value: String)
signal dismissed

const Slot = preload("res://ui/pack_slot.gd")
const Tabs = preload("res://ui/category_bar.gd")
const Stock = preload("res://craft/stock.gd")
const Nutrition = preload("res://journey/nutrition.gd")
const Works = preload("res://craft/workshop.gd")
const Book = preload("res://craft/book.gd")
const Ink = preload("res://ui/hearth_ink.gd")
const GOLD := Ink.GOLD
const PEARL := Ink.PEARL
const MIST := Color("#bed8d2")
const INK := Ink.INK

var rows: Array[Button] = []
var scroll := ScrollContainer.new()
var grid := GridContainer.new()
var note := Label.new()
var tabs := Tabs.new()
var back := Button.new()
var commit := Button.new()
var details := Button.new()
var selected: Slot
var initial: Button
var _left := VBoxContainer.new()
var _right := PanelContainer.new()
var _reader := ScrollContainer.new()
var _medallion := Control.new()
var _caption := Label.new()
var _grade := Label.new()
var _condition := Label.new()
var _detail := Label.new()
var _heading := Label.new()
var _numbers := Label.new()
var _held := Label.new()
var _summary := Label.new()
var _stats := Control.new()
var _facts := PackedInt32Array()
var _extra := Button.new()
var _effects := ""
var _factor := 1.0
var _side := 48.0
var _first := -1
var _first_food := -1
var _gap := 12
var _item := ""

static func _display_font() -> Font:
	var font:=FontVariation.new()
	font.base_font=Ink.DISPLAY
	font.variation_embolden=.42
	return font

func _label(c: Control, label: Label, value: String, pts: int, tint: Color, wrap := false) -> void:
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color",tint)
	label.add_theme_font_size_override("font_size",roundi(pts*_factor))
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text = value
	if wrap:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	c.add_child(label)

func _button(c:Control, b:Button, value:String, primary:bool) -> void:
	b.custom_minimum_size = Vector2(_side,maxf(_side,54*_factor))
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.clip_text = true
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.text = value
	b.add_theme_font_size_override("font_size",roundi(24*_factor))
	b.add_theme_stylebox_override("normal",Slot.edge(GOLD if primary else Color("#112935"),GOLD if primary else Ink.RULE))
	b.add_theme_stylebox_override("hover",Slot.edge(Color("#ffecb6") if primary else Color("#20444a"),GOLD))
	b.add_theme_stylebox_override("pressed",Slot.edge(Color("#e3b87c") if primary else Color("#435052"),PEARL))
	b.add_theme_stylebox_override("focus",Slot.edge(Color.TRANSPARENT,PEARL,2))
	for prop:String in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:
		b.add_theme_color_override(prop,INK if primary else PEARL)
	c.add_child(b)

func _glow(host:Control,base:Color,light:Color) -> void:
	var image:=GradientTexture2D.new()
	image.width=96
	image.height=96
	image.gradient=Gradient.new()
	image.gradient.colors=PackedColorArray([light,base])
	image.fill=GradientTexture2D.FILL_RADIAL
	image.fill_from=Vector2(.5,.3)
	image.fill_to=Vector2(1,1)
	var bg:=TextureRect.new()
	bg.texture=image
	bg.texture_filter=TEXTURE_FILTER_LINEAR
	bg.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	bg.mouse_filter=MOUSE_FILTER_IGNORE
	host.add_child(bg)

func _header(stack:Control, pack:Dictionary) -> void:
	var header:=HBoxContainer.new()
	header.add_theme_constant_override("separation",_gap*2)
	header.custom_minimum_size.y=_side
	stack.add_child(header)
	_label(header,_heading,"Pack",47,Color("#ffedc4"))
	_heading.add_theme_font_override("font",_display_font())
	_heading.add_theme_font_size_override("font_size",mini(72,roundi(47*_factor)))
	_heading.custom_minimum_size.x=maxf(90,ceilf(_heading.get_theme_font("font").get_string_size("Pack",HORIZONTAL_ALIGNMENT_LEFT,-1,_heading.get_theme_font_size("font_size")).x)+4)
	_label(header,_held,"%d / %d"%[pack.used,pack.limit],21,PEARL)
	_held.accessibility_name="%d of %d slots. In hand, %s."%[pack.used,pack.limit,pack.hand]
	_held.clip_text=false
	_held.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	var coin:=TextureRect.new()
	coin.texture=Ink.icon("coin")
	coin.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.texture_filter=TEXTURE_FILTER_LINEAR
	coin.self_modulate=GOLD
	coin.custom_minimum_size.x=25*_factor
	header.add_child(coin)
	_label(header,_numbers,str(pack.gold),21,PEARL)
	_numbers.accessibility_name="%d gold"%pack.gold
	_numbers.custom_minimum_size.x=maxf(76,ceilf(_numbers.get_theme_font("font").get_string_size(_numbers.text,HORIZONTAL_ALIGNMENT_LEFT,-1,_numbers.get_theme_font_size("font_size")).x)+4)
	_numbers.size_flags_horizontal=SIZE_EXPAND_FILL
	_button(header,back,"",false)
	back.size_flags_horizontal=SIZE_SHRINK_END
	back.custom_minimum_size=Vector2.ONE*_side
	back.name="Back"
	back.accessibility_name="Close pack"
	back.tooltip_text="Close pack"
	for key in ["normal","hover","pressed","focus"]:
		var bg:=back.get_theme_stylebox(key) as StyleBoxFlat
		bg.set_corner_radius_all(256)
		var inset:=floori(_side*.11)
		for edge in [SIDE_BOTTOM,SIDE_RIGHT,SIDE_LEFT,SIDE_TOP]:
			bg.set_expand_margin(edge,-inset)
	back.draw.connect(func():Ink.glyph(back,"close",back.size*.5,minf(_side*.43,44*_factor)))
	back.pressed.connect(dismissed.emit)
	var separator:=ColorRect.new()
	separator.custom_minimum_size.y=1
	separator.color=Ink.RULE
	separator.mouse_filter=MOUSE_FILTER_IGNORE
	stack.add_child(separator)

func _tab_bar(filters:Array,filter:String) -> void:
	tabs.name="Categories"
	_left.add_child(tabs)
	tabs.setup(filters,filter,_factor,_side/48.)
	tabs._row.add_theme_constant_override("separation",0)
	tabs.selected.connect(category.emit)
	for tab:Button in tabs.buttons:
		tab.clip_text=true
		tab.add_theme_font_size_override("font_size",roundi(23*_factor))
		tab.add_theme_color_override("font_pressed_color",GOLD)
		tab.add_theme_color_override("font_color",Color("#cde0dc"))
		for key in ["normal","pressed","hover","hover_pressed"]:
			var lit:bool=key in ["pressed","hover_pressed"]
			var style:=StyleBoxFlat.new()
			style.bg_color=Color("#f9cd7217") if lit else (Color("#f9cd720d") if key=="hover" else Color.TRANSPARENT)
			style.set_border_width(SIDE_BOTTOM,3 if lit else 2)
			style.border_color=GOLD if lit else Color("#b3d9cf40")
			style.set_content_margin_all(0)
			tab.add_theme_stylebox_override(key,style)
		tab.add_theme_stylebox_override("focus",Slot.edge(Color.TRANSPARENT,Ink.RULE))

func build(data: Dictionary, art: RefCounted, filter: String, factor: float, target: float, compact: bool, keyboard: bool, focus: String, focus_filter: bool, bounds: Rect2) -> void:
	# Folio scales its 15 px body font up for dense handsets. This screen
	# starts at 18–24 px. Preserve that legibility without scaling twice.
	_factor = clampf(factor*minf(bounds.size.y/720.,bounds.size.x/1280.),.85,maxf(2.,target/76.))
	_side=maxf(target,roundf(minf(bounds.size.y*.1333,bounds.size.x*.075)))
	_gap=clampi(roundi(bounds.size.y*.017),7,16)
	var panel:=StyleBoxEmpty.new()
	panel.set_content_margin_all(0)
	add_theme_stylebox_override("panel",panel)
	_glow(self,Color("#071722"),Color("#163133"))
	var margin:=MarginContainer.new()
	for key in ["left","right"]:
		margin.add_theme_constant_override("margin_"+key,roundi(bounds.size.x*.04))
	margin.add_theme_constant_override("margin_top",_gap)
	margin.add_theme_constant_override("margin_bottom",_gap*2)
	add_child(margin)
	var stack:=VBoxContainer.new()
	stack.add_theme_constant_override("separation",_gap)
	margin.add_child(stack)
	var pack:Dictionary=data.pack
	_effects=pack.effects
	_header(stack,pack)
	var body:=HBoxContainer.new()
	body.size_flags_vertical=SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",_gap*3)
	stack.add_child(body)
	_left.size_flags_horizontal=SIZE_EXPAND_FILL
	_left.add_theme_constant_override("separation",_gap*2)
	body.add_child(_left)
	_tab_bar(data.filters,filter)
	scroll.follow_focus=true
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=SIZE_EXPAND_FILL
	_left.add_child(scroll)
	grid.name="PackGrid"
	grid.size_flags_horizontal=SIZE_EXPAND_FILL
	for key in ["h_separation","v_separation"]:
		grid.add_theme_constant_override(key,_gap)
	scroll.add_child(grid)
	for row:Dictionary in data.rows:
		if filter!="All" and row.has("category") and row.category!=filter:continue
		var b:=Slot.new()
		var glyph:String=row.get("icon","")
		if row.id=="page:recipes":glyph="book"
		if row.id=="page:boons":
			glyph="lightning"
			row=row.duplicate()
			row.detail=pack.effects
		var path:="res://art/hearth_pack/%s.png"%glyph
		var icon:Texture2D=load(path) if ResourceLoader.exists(path) else art.get_icon(glyph)
		b.configure(row,icon if icon else art.get_icon("bag"),rows.size(),_factor,keyboard)
		grid.add_child(b)
		if row.get("held",false) or (_first<0 and row.has("category")):_first=rows.size()
		if _first_food<0 and row.get("category","")=="Food" and Nutrition.FILL.has(glyph):_first_food=rows.size()
		rows.append(b)
		b.focus_entered.connect(_inspect.bind(b))
		b.pressed.connect(_pressed.bind(b))
		if row.id==focus:initial=b
	_build_reader(body)
	_label(stack,note,"",16,MIST,true)
	note.max_lines_visible=1 if compact else 2
	note.visible=false
	if not initial:
		if filter=="Food" and _first_food>=0:_first=_first_food
		initial=rows[maxi(_first,0)] if not rows.is_empty() else back
	if initial is Slot:_inspect(initial)
	else:_right.hide()
	if focus_filter:initial=_active_tab()
	scroll.resized.connect(_arrange)
	tabs.resized.connect(_arrange)
	place(bounds)
	_arrange.call_deferred()

func set_shortcuts(keyboard: bool) -> void:
	for b: Slot in rows:
		if keyboard!=b._keyboard:
			b._keyboard = keyboard
			b.queue_redraw()

func place(bounds: Rect2) -> void:
	size=bounds.size.floor()
	position=bounds.position.round()
	_right.custom_minimum_size.x=maxf(_side*2+_gap*7,floorf(size.x*.433))
	# At 150% and 200% leave room for the effect and its duration
	# above the fixed actions. Longer descriptions can still scroll.
	var fraction:=clampf(.296-.14*maxf(0.,_factor-1),.15,.296)
	_medallion.custom_minimum_size.y=clampf(size.y*fraction,75,250)
	_arrange()

func _active_tab() -> Button:
	for b: Button in tabs.buttons:
		if b.button_pressed: return b
	return back

func _arrange() -> void:
	if not is_inside_tree() or rows.is_empty():return
	var uniform:=roundi(23*_factor)
	for b:Button in tabs.buttons:
		var font:=b.get_theme_font("font")
		var full_size:=roundi(23*_factor)
		var width:=font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,full_size).x
		var fit:=maxi(roundi(16*_factor),floori((tabs.size.x/tabs.buttons.size()-12)*full_size/maxf(width,1)))
		uniform=mini(uniform,fit)
	for b:Button in tabs.buttons:
		if b.get_theme_font_size("font_size")!=uniform:b.add_theme_font_size_override("font_size",uniform)
		var width:=b.get_theme_font("font").get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,uniform).x
		b.custom_minimum_size.x=maxf(_side,maxf(ceilf(width)+10,floorf(tabs.size.x/maxi(1,tabs.buttons.size()))))
	# Base cell sizes on the stable outer viewport, reserving the scrollbar
	# even when hidden. Measuring the inner grid creates a feedback loop
	# when three rows only fit while the scrollbar is already present.
	var grid_width:=maxf(0.,scroll.size.x-ceilf(scroll.get_v_scroll_bar().get_combined_minimum_size().x))
	var n:=clampi(floori((grid_width+_gap)/(_side+_gap)),1,4)
	if grid.columns!=n:grid.columns=n
	var cell_width:=floorf((grid_width-_gap*(n-1))/n)
	var tab:=_active_tab()
	var last:=rows.back() as Button
	for b:Button in tabs.buttons:
		b.focus_neighbor_top=b.get_path_to(back)
		b.focus_neighbor_bottom=b.get_path_to(rows[0])
	back.focus_neighbor_bottom=back.get_path_to(tab)
	back.focus_neighbor_top=back.get_path_to(commit)
	for i in rows.size():
		var b:=rows[i]
		b.custom_minimum_size.y=clampf(cell_width*.945,_side,maxf(_side,213))
		b.focus_neighbor_top=b.get_path_to(rows[i-n] if i>=n else tab)
		b.focus_neighbor_bottom=b.get_path_to(rows[mini(i+n,rows.size()-1)] if i/n<((rows.size()-1)/n) else details)
		b.focus_neighbor_left=b.get_path_to(rows[i-1] if i%n>0 else b)
		b.focus_neighbor_right=b.get_path_to(rows[i+1] if (i+1)%n!=0 and i+1<rows.size() else details)
	details.focus_neighbor_top=details.get_path_to(last)
	details.focus_neighbor_left=details.get_path_to(selected if selected else last)
	details.focus_neighbor_bottom=details.get_path_to(back)
	details.focus_neighbor_right=details.get_path_to(commit)
	commit.focus_neighbor_top=commit.get_path_to(last)
	commit.focus_neighbor_bottom=commit.get_path_to(back)
	commit.focus_neighbor_left=commit.get_path_to(details)

func _build_reader(parent:Control) -> void:
	var skin:=StyleBoxFlat.new()
	skin.bg_color=Color("#09192330")
	skin.set_border_width(SIDE_LEFT,1)
	skin.border_color=Ink.RULE
	_right.add_theme_stylebox_override("panel",skin)
	parent.add_child(_right)
	_glow(_right,Color("#08192150"),Color("#bc9f501d"))
	var margin:=MarginContainer.new()
	for key in ["left","right"]:
		margin.add_theme_constant_override("margin_"+key,_gap*2)
	_right.add_child(margin)
	var box:=VBoxContainer.new()
	margin.add_child(box)
	_reader.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	_reader.size_flags_vertical=SIZE_EXPAND_FILL
	_reader.follow_focus=true
	box.add_child(_reader)
	var info:=VBoxContainer.new()
	info.size_flags_horizontal=SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation",_gap)
	_reader.add_child(info)
	_medallion.mouse_filter=MOUSE_FILTER_IGNORE
	_medallion.texture_filter=TEXTURE_FILTER_LINEAR
	_medallion.draw.connect(_draw_medallion)
	info.add_child(_medallion)
	_label(info,_grade,"",18,GOLD,true)
	_label(info,_caption,"",32,Color("#ffedc4"),true)
	_caption.add_theme_font_override("font",_display_font())
	_stats.mouse_filter=MOUSE_FILTER_IGNORE
	_stats.draw.connect(_draw_stats)
	_stats.custom_minimum_size.y=38*_factor
	info.add_child(_stats)
	_label(info,_condition,"",20,MIST,true)
	_label(info,_summary,"",22,MIST,true)
	_label(info,_detail,"",21,MIST,true)
	_button(info,_extra,"See uses",false)
	_extra.pressed.connect(_use_selected)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",_gap)
	box.add_child(row)
	_button(row,details,"Details",false)
	details.name="ItemDetails"
	details.pressed.connect(_toggle)
	_button(row,commit,"Inspect",true)
	commit.name="ItemAction"
	commit.pressed.connect(_commit)

func _inspect(b:Slot) -> void:
	if selected==b:return
	if selected:selected.select_item(false)
	selected=b
	b.select_item(true)
	var entry:=b.entry
	var tags:=PackedStringArray()
	if entry.get("held",false):tags.append("Equipped")
	elif entry.get("equipped",false) or entry.id=="fins:off":tags.append("Equipped")
	else:tags.append(str(entry.get("category","Pack")).to_upper())
	if entry.get("grade",0)>0:tags.append(Stock.QUALITY[entry.grade].strip_edges())
	if entry.get("trait_name","")!="":tags.append(entry.trait_name)
	_grade.text="   ·   ".join(tags)
	_grade.add_theme_color_override("font_color",b.accent if entry.get("grade",0)>0 else GOLD)
	_condition.text="Condition   %d / 100"%entry.condition if entry.has("condition") else entry.get("freshness","")
	_caption.text=entry.get("short_name",entry.label)
	_summary.text=str(entry.get("attributes",entry.get("detail","")))
	_detail.text=str(entry.get("description",entry.get("detail","")))
	_item=""
	_facts.clear()
	commit.text=_action_label(entry)
	if entry.id in ["page:uses:berry","page:uses:apple"] or entry.id.begins_with("page:eat:"):
		_item=entry.id.get_slice(":",2)
		var fruit:=Nutrition.FRUIT.has(_item)
		var dish:Dictionary=Nutrition.FRUIT[_item] if fruit else Nutrition.meal_info(_item)
		_caption.text=dish.name
		_facts=PackedInt32Array([dish.hp,Nutrition.nourishment(_item),dish.stamina])
		_stats.accessibility_name="+%d HP, +%d food, +%d stamina"%Array(_facts)
		_summary.text=("Keep two for trail mix" if _item=="berry" else "Fresh fruit") if fruit else Works.describe(dish.effects)+" for "+_duration(dish.left)
		_detail.text=_stats.accessibility_name
		if fruit:
			_detail.text+="\nKeep two berries for trail mix." if _item=="berry" else "\nPicked from an apple tree."
		else:
			_detail.text+="\n"+dish.role+" · "+_summary.text
			var recipe:Dictionary=Book.RECIPES.get(Stock.base(_item),{})
			if recipe:_detail.text+="\n"+Book.STATIONS[recipe.station]+" · "+Stock.list(Stock.bill(recipe.cost,1))
		if _replace_warning():
			commit.text="Compare"
			_summary.text="Replaces your "+str(dish.role)+" effect"
		else:
			commit.text="Drink" if Stock.base(_item) in ["tonic","ale","ember_cordial"] else "Eat"
	elif entry.has("category") and entry.get("amount",0)>0:
		_detail.text+="\nIn pack   ×%d"%entry.amount
	commit.accessibility_name=commit.text+", "+_caption.text
	details.focus_neighbor_left=details.get_path_to(b)
	_medallion.queue_redraw()
	_stats.queue_redraw()
	_show_details(false)

func _duration(seconds:float) -> String:
	var sec:=roundi(seconds)
	if sec%60==0:return "%d min"%(sec/60)
	return "%d min %d s"%[floori(seconds/60.),sec%60]

func _replace_warning() -> bool:
	if _item.is_empty() or Nutrition.FRUIT.has(_item):return false
	return _effects.contains(str(Book.MEALS[Stock.base(_item)][1])+" ")

func _show_details(open:bool) -> void:
	details.text="Back" if open else "Details"
	details.accessibility_name=details.text+", "+_caption.text
	_medallion.visible=not open
	_detail.visible=open
	_summary.visible=not open and not _summary.text.is_empty()
	_condition.visible=not _condition.text.is_empty()
	_stats.visible=not open and not _facts.is_empty()
	_extra.visible=open and Nutrition.FRUIT.has(_item)
	_reader.scroll_vertical=0

func _toggle() -> void:
	_show_details(not _detail.visible)

func _action_label(item:Dictionary) -> String:
	if item.id=="page:recipes":return "Recipes"
	if item.id=="page:boons":return "Effects"
	if item.get("held",false):return "Loadout"
	if item.id=="oil":return "Apply oil"
	if item.id=="eat:poultice":return "Use"
	if item.id=="fins:off" or item.id.begins_with("gear-unequip:"):return "Remove"
	if item.id=="fins:on" or item.id.begins_with("gear-equip:"):return "Equip"
	return "See uses"

func _pressed(b:Slot) -> void:
	b.grab_focus()
	_inspect(b)
	if not b.entry.has("category"):_use_selected()

func _commit() -> void:
	# Directly consume this exact graded stack. Replacing a role always
	# opens the game's comparison and confirmation sheet first.
	if not _item.is_empty() and not _replace_warning():action.emit("eat:"+_item)
	else:_use_selected()

func _use_selected() -> void:
	if is_instance_valid(selected):
		action.emit("go:combat:gear" if selected.entry.get("held",false) else str(selected.entry.id))

func _draw_medallion() -> void:
	if not selected:return
	var center:=(_medallion.size*.5).round()
	var half:=floorf(minf(center.x,center.y))
	if half<2:return
	if selected.entry.has("category") and selected.art:
		var r:=Rect2(center-Vector2.ONE*half,Vector2.ONE*half*2)
		_medallion.draw_texture_rect(selected.art,Rect2(r.position+Vector2(0,7),r.size),false,Color("#01091077"))
		_medallion.draw_texture_rect(selected.art,r,false)
	else:Ink.glyph(_medallion,"journal" if selected.entry.id=="page:recipes" else "mark",center,half,GOLD)

func _draw_stats() -> void:
	if _facts.is_empty():return
	var icons:=["heart","food","bolt"]
	var palette:=[Color("#ff9083"),GOLD,Color("#8decba")]
	var font:=_stats.get_theme_default_font()
	var width:=minf(_stats.size.x,318*_factor)/3.
	var px:=mini(roundi(27*_factor),floori(width*.27))
	if px<6:return
	for i in 3:
		var text:="+%d"%_facts[i]
		var w:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		var center:=Vector2(_stats.size.x*.5+width*(i-1),_stats.size.y*.5)
		var x:=center.x-(w+px*1.36)*.5
		Ink.glyph(_stats,icons[i],Vector2(x+px*.56,center.y),px*1.17,palette[i])
		_stats.draw_string(font,Vector2(x+px*1.36,center.y+px*.35),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,PEARL)
