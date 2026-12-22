extends SceneTree
const Folio = preload("res://ui/folio.gd")
class Art extends RefCounted:
	func get_icon(_id: String) -> Texture2D: return null
	func portrait(_id: String) -> Texture2D: return null
var checks := 0
var failures := 0
var chosen: Array[String] = []
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL inventory filter ",label)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	root.size = Vector2i(1280,720)
	if not InputMap.has_action("ed_pause"):
		InputMap.add_action("ed_pause")
	var page := Folio.new()
	root.add_child(page)
	page.setup(Art.new(),Art.new())
	page.selected.connect(func(id: String) -> void: chosen.append(id))
	var data := {"title":"Pack","filters":["All","Food","Gear","Materials"],"rows":[
		{"id":"eat:stew","label":"Stew ×2","detail":"Heals 15","category":"Food"},
		{"id":"gear-equip:g1","label":"Sword 80/100","detail":"Equip","category":"Gear"},
		{"id":"page:uses:wood","label":"Wood ×8","detail":"See uses","category":"Materials"},
		{"id":"page:recipes","label":"Recipe book","detail":"Craft"}]}
	page.open_panel("craft:bag",data,1.0)
	await process_frame
	await process_frame
	check(page.rows.size() == 4,"All lists every item and shortcut")
	var tabs = page.find_child("Categories",true,false)
	check(tabs != null,"filters displayed")
	if tabs:
		var click_pos: Vector2 = tabs.buttons[1].get_global_rect().get_center()
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.position = click_pos
		mouse.global_position = click_pos
		mouse.pressed = true
		root.push_input(mouse,true)
		await process_frame
		mouse = InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.position = click_pos
		mouse.global_position = click_pos
		mouse.pressed = false
		root.push_input(mouse,true)
		await process_frame
		await process_frame
		check(page.rows.size() == 2,"Food retains food plus utility")
		check(page.rows[0].get_meta("id") == "eat:stew" and page.rows[1].get_meta("id") == "page:recipes","Food action IDs unchanged")
		check(page.rows[0].accessibility_description == "Heals 15","critical details preserved")
		var key := InputEventKey.new()
		key.keycode = KEY_1
		key.pressed = true
		page.shortcut(key)
		check(chosen == ["eat:stew"],"numeric shortcut selects visible first row")
		tabs = page.find_child("Categories",true,false)
		tabs.buttons[2].pressed.emit()
		await process_frame
		await process_frame
		check(page.rows.size() == 2 and page.rows[0].get_meta("id") == "gear-equip:g1","Gear preserves instance ID")
		tabs = page.find_child("Categories",true,false)
		tabs.buttons[3].pressed.emit()
		await process_frame
		await process_frame
		check(page.rows.size() == 2 and page.rows[0].get_meta("id") == "page:uses:wood","Materials preserves action")
		page.open_panel("craft:bag",data,1.5)
		await process_frame
		await process_frame
		check(page.rows.size() == 2 and page.rows[0].get_meta("id") == "page:uses:wood","filter survives same-page redraw")
		page.open_panel("root:pause",{"title":"Pause","rows":[]},1.0)
		page.open_panel("craft:bag",data,1.0)
		await process_frame
		await process_frame
		check(page.rows.size() == 4,"new visit resets to All")
	page.queue_free()
	await process_frame
	print("Inventory filter UI %d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)
