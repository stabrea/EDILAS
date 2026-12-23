extends PanelContainer
## Filtered pack keeps inspection separate from spending or equipping an item.
signal action(id: String)
signal category(value: String)
signal dismissed

const Slot = preload("res://ui/pack_slot.gd")
const Tabs = preload("res://ui/category_bar.gd")
const Stock = preload("res://craft/stock.gd")
const DISPLAY: Font = preload("res://fonts/Cinzel.ttf")
const GOLD := Color("#ffda90")
const MINT := Color("#a6ddcb")
const PEARL := Color("#fff0d4")
const MIST := Color("#b9cecf")
const INK := Color("#091924")
var rows: Array[Button] = []
var scroll := ScrollContainer.new()
var grid := GridContainer.new()
var note := Label.new()
var tabs := Tabs.new()
var back := Button.new()
var commit := Button.new()
var selected: Slot
var initial: Button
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
var _factor := 1.0
var _side := 48.0
var _compact := false
var _first := 0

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

func _button(c: Control, b: Button, value: String, primary: bool) -> void:
	b.custom_minimum_size = Vector2(_side,maxf(_side,36*_factor))
	b.clip_text = true
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.text = value
	b.add_theme_font_size_override("font_size",roundi(17*_factor))
	b.add_theme_stylebox_override("normal",Slot.edge(GOLD if primary else Color("#112935"),GOLD if primary else Color("#556964")))
	b.add_theme_stylebox_override("hover",Slot.edge(Color("#ffecb6") if primary else Color("#20444a"),GOLD))
	b.add_theme_stylebox_override("pressed",Slot.edge(Color("#e3b87c") if primary else Color("#435052"),PEARL))
	b.add_theme_stylebox_override("focus",Slot.edge(Color.TRANSPARENT,PEARL,2))
	for prop: String in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:
		b.add_theme_color_override(prop,INK if primary else GOLD)
	c.add_child(b)

func build(data: Dictionary, art: RefCounted, filter: String, factor: float, target: float, compact: bool, keyboard: bool, focus: String, focus_filter: bool, bounds: Rect2) -> void:
	_factor = factor
	_side = target
	_compact = compact
	var panel := Slot.edge(Color("#081923fc"),Color("#aa8650"))
	panel.shadow_size = 20
	panel.shadow_color = Color("#00000077")
	var inset := 14 if compact else 22
	panel.set_content_margin_all(inset)
	add_theme_stylebox_override("panel",panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",12)
	add_child(stack)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",14)
	stack.add_child(header)
	var emblem := TextureRect.new()
	emblem.texture = art.get_icon("bag")
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.texture_filter = TEXTURE_FILTER_NEAREST
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.custom_minimum_size.x = 42*minf(factor,1.6)
	header.add_child(emblem)
	_label(header,_heading,"Pack" if compact else data.title,27,GOLD)
	_heading.add_theme_font_override("font",DISPLAY)
	_heading.add_theme_font_size_override("font_size",mini(roundi(29*factor),48))
	_heading.size_flags_horizontal = SIZE_EXPAND_FILL
	_heading.size_flags_stretch_ratio = 1.24
	var pack: Dictionary = data.pack
	_label(header,_held,"In hand   ·   "+str(pack.hand),16,MINT)
	_held.size_flags_horizontal = SIZE_EXPAND_FILL
	_held.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_held.accessibility_name = "In hand, "+str(pack.hand)
	_held.visible = not compact
	_label(header,_numbers,"%d / %d    ·    %dg"%[pack.used,pack.limit,pack.gold],17,PEARL)
	_numbers.accessibility_name = "%d of %d slots. %d gold."%[pack.used,pack.limit,pack.gold]
	_numbers.clip_text = false
	_numbers.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_numbers.add_theme_color_override("font_color",GOLD)
	_numbers.custom_minimum_size.x = ceilf(_numbers.get_theme_font("font").get_string_size(
		_numbers.text,HORIZONTAL_ALIGNMENT_LEFT,-1,_numbers.get_theme_font_size("font_size")).x)+4
	_button(header,back,"Back",false)
	back.name = "Back"
	back.custom_minimum_size.x = maxf(_side,78*factor)
	back.pressed.connect(dismissed.emit)
	tabs.name = "Categories"
	stack.add_child(tabs)
	tabs.setup(data.filters,filter,factor,target/48.0)
	tabs.selected.connect(category.emit)
	for tab: Button in tabs.buttons:
		tab.custom_minimum_size.x = maxf(_side,97*factor)
		tab.add_theme_stylebox_override("normal",Slot.edge(Color("#122b33"),Color("#2d454b")))
		tab.add_theme_stylebox_override("pressed",Slot.edge(Color("#39534f"),GOLD))
		tab.add_theme_stylebox_override("focus",Slot.edge(Color.TRANSPARENT,PEARL,2))
	var body := HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",14)
	stack.add_child(body)
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(scroll)
	grid.name = "PackGrid"
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	for key: String in ["h_separation","v_separation"]:
		grid.add_theme_constant_override(key,9)
	scroll.add_child(grid)
	var idx := 0
	for row: Dictionary in data.rows:
		if filter!="All" and row.has("category") and row.category!=filter:
			continue
		var b := Slot.new()
		var glyph: String = row.get("icon","")
		if row.id=="page:recipes": glyph = "book"
		if row.id=="page:boons":
			glyph = "lightning"
			row = row.duplicate()
			row.detail = pack.effects
		var icon: Texture2D = art.get_icon(glyph)
		b.configure(row,icon if icon else art.get_icon("bag"),idx,factor,keyboard)
		grid.add_child(b)
		rows.append(b)
		b.focus_entered.connect(_inspect.bind(b))
		b.pressed.connect(_pressed.bind(b))
		if row.get("held",false): _first=idx
		if row.id==focus: initial=b
		idx+=1
	_build_reader(body)
	_label(stack,note,"",15,MINT,true)
	note.max_lines_visible = 2 if not compact else 1
	note.visible = false
	if not initial: initial = rows[_first] if not rows.is_empty() else back
	if initial is Slot:
		_inspect(initial)
	else:
		_right.hide()
	if focus_filter:
		initial = _active_tab()
	grid.resized.connect(_arrange)
	place(bounds)
	_arrange.call_deferred()

func set_shortcuts(keyboard: bool) -> void:
	for b: Slot in rows:
		if keyboard!=b._keyboard:
			b._keyboard = keyboard
			b.queue_redraw()

func place(bounds: Rect2) -> void:
	var edge := 12 if _compact else mini(38,roundi(bounds.size.y*0.045))
	size = (bounds.size - Vector2.ONE*2.0*edge).min(Vector2(970*minf(_factor,1.35),622*minf(_factor,1.65))).floor()
	position = (bounds.get_center()-size*0.5).round()
	_right.custom_minimum_size.x = floorf(size.x*(0.41 if _factor>1.2 else 0.385))
	_held.visible = not _compact and size.x>=660*_factor
	_medallion.custom_minimum_size.y = clampf(size.y*0.26,95,172)
	_medallion.visible = not _compact and size.y>=390*_factor
	_arrange()

func _active_tab() -> Button:
	for b: Button in tabs.buttons:
		if b.button_pressed: return b
	return back

func _arrange() -> void:
	if not is_inside_tree() or rows.is_empty():
		return
	var n := maxi(1,mini(5,floori((grid.size.x+9.0)/(maxf(_side,116.0*minf(_factor,1.5))+9.0))))
	grid.columns = n
	var row_height := maxf(_side, minf(248, 125.0*_factor))
	var tab := _active_tab()
	var last := rows.back() as Button
	for b: Button in tabs.buttons:
		b.focus_neighbor_top = b.get_path_to(back)
		b.focus_neighbor_bottom = b.get_path_to(rows[0])
	back.focus_neighbor_bottom = back.get_path_to(tab)
	back.focus_neighbor_top = back.get_path_to(commit)
	for i: int in rows.size():
		var b := rows[i]
		b.custom_minimum_size.y = row_height
		b.focus_neighbor_top = b.get_path_to(rows[i-n] if i>=n else tab)
		b.focus_neighbor_bottom = b.get_path_to(rows[mini(i+n,rows.size()-1)] if i/n<((rows.size()-1)/n) else commit)
		b.focus_neighbor_left = b.get_path_to(rows[i-1] if i%n>0 else b)
		b.focus_neighbor_right = b.get_path_to(rows[i+1] if (i+1)%n!=0 and i+1<rows.size() else commit)
	commit.focus_neighbor_top = commit.get_path_to(last)
	commit.focus_neighbor_bottom = commit.get_path_to(back)
	commit.focus_neighbor_left = commit.get_path_to(selected if selected else last)

func _build_reader(parent: Control) -> void:
	var skin := Slot.edge(Color("#0e242f"),Color("#435256"))
	skin.set_content_margin_all(14)
	_right.add_theme_stylebox_override("panel",skin)
	parent.add_child(_right)
	var box := VBoxContainer.new()
	_right.add_child(box)
	_reader.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_reader.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(_reader)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation",8)
	_reader.add_child(info)
	_medallion.mouse_filter = MOUSE_FILTER_IGNORE
	_medallion.texture_filter = TEXTURE_FILTER_NEAREST
	_medallion.draw.connect(_draw_medallion)
	info.add_child(_medallion)
	_label(info,_caption,"",22,PEARL,true)
	_caption.add_theme_font_override("font",DISPLAY)
	_label(info,_grade,"",16,MINT,true)
	_label(info,_condition,"",16,GOLD,true)
	_label(info,_detail,"",16,MIST,true)
	_button(box,commit,"Inspect",true)
	commit.name = "ItemAction"
	commit.pressed.connect(_use_selected)

func _inspect(b: Slot) -> void:
	if selected==b: return
	if selected: selected.select_item(false)
	selected = b
	b.select_item(true)
	var item := b.entry
	_caption.text = item.get("short_name",item.label)
	var tags := PackedStringArray()
	if item.get("held",false):
		tags.append("In hand")
	elif item.get("equipped",false) or item.id=="fins:off":
		tags.append("Equipped")
	elif item.has("category"):
		tags.append(item.category)
	if item.get("grade",0)>0: tags.append(Stock.QUALITY[item.grade].strip_edges())
	if item.get("trait_name","")!="": tags.append(item.trait_name)
	if item.get("amount",0)>1: tags.append("×%d"%item.amount)
	_grade.text = "   ·   ".join(tags)
	_grade.add_theme_color_override("font_color",b.accent if item.get("grade",0)>0 else MINT)
	_grade.visible = not tags.is_empty()
	_condition.text = "Condition   %d / 100"%item.condition if item.has("condition") else ""
	_condition.visible = item.has("condition")
	_detail.text = str(item.get("attributes",""))+"\n" if item.has("attributes") else ""
	_detail.text += str(item.get("description",item.get("detail","")))
	commit.text = _action_label(item)
	commit.accessibility_name = commit.text+", "+_caption.text
	commit.focus_neighbor_left = commit.get_path_to(b)
	_reader.scroll_vertical = 0
	_medallion.queue_redraw()

func _action_label(item: Dictionary) -> String:
	if item.id=="page:recipes": return "Open recipes"
	if item.id=="page:boons": return "View effects"
	if item.get("held",false): return "View gear"
	if item.id=="oil": return "Apply oil"
	if item.id=="eat:poultice": return "Use poultice"
	if item.id=="fins:off" or item.id.begins_with("gear-unequip:"): return "Remove"
	if item.id=="fins:on" or item.id.begins_with("gear-equip:"): return "Equip"
	if item.id=="page:uses:berry": return "Eat or cook"
	if item.id=="page:uses:apple": return "Eat apple"
	if item.id.begins_with("page:eat:"): return "Meal details"
	return "See uses"

func _pressed(b: Slot) -> void:
	_inspect(b)
	# Touch and mouse can inspect without spending a scarce item. The
	# separate gold action is also accessible from the directional grid.
	if not b.entry.has("category"):
		_use_selected()

func _use_selected() -> void:
	if is_instance_valid(selected):
		# The held instance is already equipped. Its inspector opens the
		# gear page instead of sending a redundant equip operation.
		action.emit("go:combat:gear" if selected.entry.get("held",false) else str(selected.entry.id))

func _draw_medallion() -> void:
	if not selected: return
	var center := (_medallion.size*0.5).round()
	var r := minf(center.x,center.y)*0.89
	if r<8: return
	var hue := selected.accent
	for i: int in range(9,0,-1):
		_medallion.draw_circle(center,r*i/9.0,Color(hue,0.026))
	_medallion.draw_arc(center,r,0,TAU,72,Color(hue,0.47),1.6,true)
	_medallion.draw_arc(center,r*0.91,0,TAU,72,Color(hue,0.2),1.1,true)
	for i: int in 32:
		var axis := Vector2.from_angle(i*TAU/32)
		var a := center+axis*r
		if i%8==0:
			var d := axis.orthogonal()*4
			_medallion.draw_colored_polygon(PackedVector2Array([a-axis*9,a+d,a+axis*7,a-d]),GOLD)
		else:
			_medallion.draw_line(a-axis*3,a,Color(hue,0.54),1.5,true)
	if selected.art:
		var half := floorf(r*0.725)
		_medallion.draw_texture_rect(selected.art,Rect2(center-Vector2.ONE*half,Vector2.ONE*half*2),false)
