extends SceneTree
## Only synthetic records in a disposable test root.
const Game = preload("res://main.gd")
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Appearance = preload("res://actors/appearance.gd")
const Profiles = preload("res://ui/creator_profiles.gd")
const Probe = preload("res://tests/fixtures/folio_compact_probe.gd")
var game := Game.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL record picker ",label)

func settle() -> void:
	for i: int in 8:
		await process_frame

func capture(label: String) -> void:
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://evidence/records-"+label+".png")==OK,"capture")

func validate_grid(folio: Control, target: float) -> void:
	var boxes: Array[Rect2] = []
	for b: Button in folio.rows:
		var rect := b.get_global_rect()
		check(rect.size.x>=target and rect.size.y>=target,"target "+str(rect))
		check(rect.position.x>=folio.scroll.get_global_rect().position.x-1 and rect.end.x<=folio.scroll.get_global_rect().end.x+1,"no horizontal clip")
		for prior: Rect2 in boxes:
			check(not prior.intersects(rect),"no overlaps")
		boxes.append(rect)
		check(b.mouse_filter==Control.MOUSE_FILTER_PASS and b.accessibility_name.ends_with("empty"),"input and narration")
		check(b.get_node_or_null(b.focus_neighbor_top)!=null and b.get_node_or_null(b.focus_neighbor_bottom)!=null,"vertical navigation")
	check(folio.rows[0].get_node(folio.rows[0].focus_neighbor_right)==folio.rows[1],"right selects next")
	var cols: int = folio.rows[0].get_parent().columns
	check(folio.rows[0].get_node(folio.rows[0].focus_neighbor_bottom)==folio.rows[cols],"down selects next row")

func run() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	game.testing = true
	root.add_child(game)
	await settle()
	game._action("start")
	await settle()
	var page := game.folio
	check(page.rows.size()==Archive.SLOT_COUNT,"all slots offered")
	validate_grid(page,48.0)
	await capture("new")
	page.rows.back().pressed.emit()
	check(game.pages.slot==Archive.SLOT_COUNT and game.creator.visible,"last slot opens creator")
	game._back()
	game._back()
	check(not game.archive.occupied(Archive.SLOT_COUNT),"cancel leaves no save behind")
	var frame := Control.new()
	root.add_child(frame)
	frame.size = Vector2(1280,960)
	var small := Probe.new()
	frame.add_child(small)
	small.setup(game.icons,game.actors)
	small.set_touch_mode(true)
	small.open_panel("root:new",game.pages.make(null,"new"),2.0)
	await settle()
	validate_grid(small,192.0)
	small.rows.back().grab_focus()
	await settle()
	check(small.scroll.scroll_vertical>0 and small.scroll.get_global_rect().has_point(small.rows.back().get_global_rect().get_center()),"last slot scrolls into view")
	frame.queue_free()
	await settle()
	var s := Session.new()
	for n: int in range(1,4):
		s.begin(n,1927+n,n-1)
		Appearance.apply(s.s,Appearance.preset(n))
		if n==2:
			s.move_to("dungeon","dungeon0",0,2)
		check(game.archive.write(s.s),"write fixture")
	var digest := FileAccess.get_sha256(game.archive._path(2,0))
	game._action("start")
	await settle()
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_1
	page.shortcut(key)
	check(game.stack==["root:new"],"occupied slot cannot redirect to a different record")
	key.keycode = KEY_4
	page.shortcut(key)
	check(game.pages.slot==4 and game.creator.visible,"number shortcuts follow record ID")
	game._back()
	game._back()
	game._action("records")
	await settle()
	check(page.rows.size()==4 and page.rows.back().get_meta("id")=="page:transfer","saved list plus transfer")
	check(page.rows[1].accessibility_description.contains("Old Mines · Floor 2"),"exact room")
	for i: int in 3:
		check(page.rows[i].find_child("Pilgrim",true,false) is TextureRect,"portrait")
		check(page._source_data.rows[i].look==Appearance.preset(i+1),"saved look")
	await capture("pilgrims")
	game._back()
	for n: int in range(4,Archive.SLOT_COUNT+1):
		s.begin(n,1789+n,1)
		var look := Appearance.preset(n%4)
		look.pin = n / 4 % 3
		Appearance.apply(s.s,look)
		check(game.archive.write(s.s),"fill remaining slot")
	game._action("start")
	await settle()
	check(page.rows.size()==1 and page.rows[0].get_meta("id")=="back","full archive has no open slot")
	game._back()
	var file := FileAccess.open(game.archive._path(4,0),FileAccess.WRITE)
	file.store_string("corrupt")
	file.close()
	var start := Time.get_ticks_usec()
	game._action("records")
	print("Populated 12 records in ",Time.get_ticks_usec()-start," us")
	await settle()
	check(page.rows.size()==Archive.SLOT_COUNT+1 and not page._source_data.rows[3].has("look"),"corrupt slot cannot adopt another look")
	var strips := 0
	for c: Node in page.get_children():
		if c is Profiles:
			strips += 1
			check(c.looks.size()<=4,"portrait group bounded")
	check(strips>0 and strips<=3,"bounded strips")
	page.rows.back().grab_focus()
	await settle()
	check(page.scroll.get_global_rect().has_point(page.rows.back().get_global_rect().get_center()),"transfer reachable at capacity")
	check(FileAccess.get_sha256(game.archive._path(2,0))==digest and not FileAccess.file_exists(game.archive._path(2,1)),"archive remains unchanged")
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	print("Record displays ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
