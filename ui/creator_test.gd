extends SceneTree
const Creator = preload("res://ui/creator.gd")
const Appearance = preload("res://actors/appearance.gd")
var creator := Creator.new()
var failures := 0
var checks := 0
var committed := {}
var worn := {}

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL creator ",label)

func frames() -> void:
	for i in 7:
		await process_frame

func choose(id: String) -> void:
	for b: Button in creator.rows:
		if b.get_meta("id") == id:
			b.pressed.emit()
			await frames()
			return
	check(false,"No button: "+id)

func _turn() -> void:
	var p := creator.stage.get_global_rect().get_center()
	var original := creator.stage.yaw
	for down: bool in [true,false]:
		var touch := InputEventScreenTouch.new()
		touch.pressed = down
		touch.position = p
		root.push_input(touch,true)
		if down:
			var drag := InputEventScreenDrag.new()
			drag.relative = Vector2(45,0)
			drag.position = p+drag.relative
			root.push_input(drag,true)
		await process_frame
	check(not is_equal_approx(creator.stage.yaw,original),"touch drag turns model")
	original = creator.stage.yaw
	for down: bool in [true,false]:
		var key := InputEventMouseButton.new()
		key.position = p
		key.button_index = MOUSE_BUTTON_LEFT
		key.pressed = down
		root.push_input(key,true)
		if down:
			var drag := InputEventMouseMotion.new()
			drag.relative = Vector2(80,0)
			drag.position = p+drag.relative
			drag.button_mask = MOUSE_BUTTON_MASK_LEFT
			root.push_input(drag,true)
		await process_frame
	check(not is_equal_approx(creator.stage.yaw,original),"mouse drag turns model")

func _bounds() -> void:
	var panel := creator._panel
	var screen := Rect2(Vector2.ZERO,creator.size)
	check(screen.grow(1).encloses(panel.get_rect()),"panel overflow "+str([screen,panel.get_rect()]))
	check(screen.grow(1).encloses(creator._toolbar.get_rect()),"toolbar overflow "+str([screen,creator._toolbar.get_rect()]))
	check(not panel.get_rect().intersects(creator.stage.get_rect()),"view and sheet overlap "+str(screen))
	check(creator._scroll.get_h_scroll_bar().max_value<=creator._scroll.size.x+1,"horizontal scroll "+str(screen))
	check(creator._scroll.size.y>creator._target,"customization available "+str(screen))
	for b: Button in creator.rows:
		check(b.size.y>=creator._target,"minimum action height "+b.text)
		var pts := b.get_theme_font_size("font_size")
		var font := b.get_theme_font("font")
		var expected := font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pts).x
		check(expected<=b.size.x+1,"cropped caption "+str([screen.size,b.text,b.size.x,expected]))
	print("creator geometry ",screen.size," scale ",creator._factor," stage ",creator.stage.size," panel ",panel.size," visible list ",creator._scroll.size," content ",creator._choices.size)

func _run() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		creator.free()
		quit(1)
		return
	root.add_child(creator)
	creator.begin.connect(func(level: int,style: Dictionary) -> void: committed = {"level":level,"style":style})
	creator.worn.connect(func(style: Dictionary) -> void: worn = style)
	creator.reroll.connect(func() -> void: creator.set_seed_value(408277))
	creator.present({},123,1,false,1.0,false)
	await frames()
	check(root.gui_get_focus_owner()==creator._accept,"begin focus")
	_bounds()
	await _turn()
	await choose("preset:1")
	check(creator.look==Appearance.preset(1),"visible preset")
	var original := creator.stage.yaw
	await choose("turn_left")
	check(not is_equal_approx(creator.stage.yaw,original),"turn")
	await choose("tab:1")
	check(creator.stage.is_zoomed,"face zoom")
	await choose("hair:2")
	await choose("accessory:2")
	check(creator.look.hair==2 and creator.look.hood==1 and creator.look.accessory==2,"face editing")
	await choose("tab:2")
	check(not creator.stage.is_zoomed,"wardrobe zoom")
	await choose("cloak:2")
	await choose("outfit:3")
	await choose("pin:2")
	await choose("difficulty:2")
	await choose("reroll")
	check(creator.level==2 and creator._seed==408277,"difficulty and world")
	await choose("begin:2")
	check(committed.get("level")==2 and committed.get("style")==creator.look,"chosen look")
	creator.hide()
	await frames()
	check(not creator.stage.is_processing() and creator.stage._world.render_target_update_mode==SubViewport.UPDATE_DISABLED,"hidden view idle")
	creator.size=Vector2(1280,960)
	creator.present(committed.style,1579950320,1,false,1.5,true)
	await frames()
	creator._rebuild(4.0)
	await frames()
	_bounds()
	await choose("tab:1")
	_bounds()
	for bounds: Vector2 in [Vector2(1280,720),Vector2(1280,1150),Vector2(1560,720),Vector2(1280,2100)]:
		for factor: float in [1.5,2.0]:
			creator.size=bounds
			creator.present(committed.style,123,1,false,factor,true)
			await frames()
			_bounds()
			await choose("tab:1")
			_bounds()
			await choose("tab:2")
			_bounds()
	creator.present(committed.style,123,1,true,1.0,true)
	await frames()
	await choose("hood:2")
	await choose("wear_style")
	check(worn.get("hood")==2 and committed.style.hood!=2,"wear style is independent")
	creator.queue_free()
	await frames()
	print("Creator checks ",checks," failures ",failures)
	quit(1 if failures else 0)
