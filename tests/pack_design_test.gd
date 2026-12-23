extends SceneTree
## Exercise the live inventory panel without touching any player records.
const Probe = preload("res://tests/fixtures/folio_compact_probe.gd")
const Icons = preload("res://icons/icons.gd")
const Actors = preload("res://actors/actors.gd")
const PackUI = preload("res://ui/pack_panel.gd")
const Session = preload("res://core/session.gd")
var checks := 0
var failures := 0
var selected: Array[String] = []
var page := Probe.new()

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		printerr("FAIL pack ",label)
		failures+=1

func settle() -> void:
	for i: int in 7:
		await process_frame

func click(b: Button) -> void:
	var p := b.get_global_rect().get_center()
	for down: bool in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = p
		e.pressed = down
		root.push_input(e,true)
		await process_frame
	await settle()

func find_row(id: String) -> Button:
	for b: Button in page.rows:
		if b.get_meta("id")==id: return b
	return null

func run() -> void:
	var session := Session.new()
	session.begin(1,1927,1)
	var s := session.s
	check(s.trade({},{"sword":1,"axe":1,"hide_coat":1,"stew@2":4,"trail_mix":5,"ore":14,"reed_fins":1}),"supplies")
	var hand: String = s.craft.gear.equipped_weapon
	var spare := ""
	for item: Dictionary in s.craft.gear.instances.values():
		if item.kind=="sword" and item.id!=hand:
			item.affix="keen"
			item.durability=34
			spare = item.id
	var before := var_to_bytes([s.bag,s.craft,s.hp,s.gold])
	var data: Dictionary = session.craft.panel(s,"bag")
	var host := Control.new()
	host.size = Vector2(1280,720)
	root.add_child(host)
	host.add_child(page)
	page.setup(Icons.new(),Actors.new())
	page.selected.connect(func(id: String)->void: selected.append(id))
	page.ratio = 0.0
	page.open_panel("craft:bag",data,1.0)
	await settle()
	var panel := page.book as PackUI
	check(panel!=null and panel.selected.entry.id=="gear-equip:"+hand,"held weapon selected on open")
	if panel==null:
		quit(1)
		return
	check(panel.rows.size()==data.rows.size(),"all actions reachable")
	page.set_touch_mode(true)
	check(not panel.selected._keyboard,"touch removes keyboard numbers")
	page.set_gamepad_mode(true)
	page.set_touch_mode(false)
	check(not panel.selected._keyboard,"gamepad keeps keyboard numbers hidden")
	page.set_gamepad_mode(false)
	check(panel.selected._keyboard,"keyboard restores shortcuts")
	var wood := find_row("page:uses:wood")
	check(wood.entry.description.contains("Prospector Pick") and wood.entry.description.contains("Workbench") and wood.entry.description.contains("Iron 0/3"),"actual recipe and live material shortage")
	check(panel.grid.columns>=3 and panel.scroll.size.y>=290,"grid")
	var blade := find_row("gear-equip:"+spare)
	check(blade!=null and not blade.entry.equipped and blade.entry.condition==34,"same item, distinct condition")
	await click(blade)
	check(selected.is_empty() and panel.selected==blade and panel._grade.text.contains("Keen") and panel._condition.text.contains("34"),"inspect before spending")
	await click(panel.commit)
	check(selected==["gear-equip:"+spare],"commit selects exact equipment instance")
	await click(panel.tabs.buttons[1])
	panel = page.book as PackUI
	var food := find_row("page:eat:stew@2")
	check(food!=null and food.entry.grade==2 and food.entry.amount==4,"gold grade and count")
	check(find_row("page:recipes")!=null and find_row("gear-equip:"+hand)==null,"category preserves recipe link")
	food.grab_focus()
	check(panel._grade.text.contains("Gold"),"grade also identified by text")
	var accept := InputEventAction.new()
	accept.action = "ui_accept"
	accept.pressed = true
	check(page.shortcut(accept) and selected.back()=="page:eat:stew@2","accept inspected meal")
	page.close()
	for config: Array in [[1280,720,0.0,1.0],[1680,720,0.0,1.5],[1280,1150,0.0,1.5],[1280,720,0.0,2.0],[1280,960,4.0,2.0]]:
		host.size = Vector2(config[0],config[1])
		page.ratio = config[2]
		page.set_touch_mode(config[3]!=1.0)
		page.open_panel("craft:bag",data,config[3])
		await settle()
		panel=page.book
		var bounds := Rect2(Vector2.ZERO,host.size)
		var min_size := maxf(1,config[2])*48
		check(bounds.grow(1).encloses(panel.get_global_rect()),"panel in bounds "+str([config,panel.get_global_rect()]))
		check(panel.scroll.size.y>=min_size,"scrollable grid")
		check(panel._numbers.size.x>=panel._numbers.custom_minimum_size.x and panel._numbers.size.x>70 and panel._numbers.text.contains(str(s.gold)),"capacity and gold visible")
		check(not panel._numbers.get_global_rect().intersects(panel.back.get_global_rect()),"header separation")
		check(panel._heading.size.x>=90,"readable header")
		check(panel.commit.size.y>=min_size and panel.back.size.y>=min_size,"buttons in reach")
		for b: Button in page.rows:
			check(b.size.x>=min_size and b.size.y>=min_size,"tile size "+str([b.size,config]))
			check(b.get_global_rect().end.x<=panel.scroll.get_global_rect().end.x+1,"tile clipped horizontally")
			check(not b.accessibility_name.is_empty(),"spoken item name")
			check(b.get_node_or_null(b.focus_neighbor_right)!=null and b.get_node_or_null(b.focus_neighbor_bottom)!=null,"controller navigation")
		page.rows.back().grab_focus()
		await settle()
		check(panel.scroll.get_global_rect().has_point(page.rows.back().get_global_rect().get_center()),"last item reachable")
		page.close()
	check(before==var_to_bytes([s.bag,s.craft,s.hp,s.gold]),"browsing and preview cannot alter gameplay")
	host.queue_free()
	await process_frame
	print("Pack presentation ",checks," checks, ",failures," failures")
	quit(int(failures>0))
