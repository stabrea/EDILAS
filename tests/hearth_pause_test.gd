extends SceneTree
## Touch page uses normal action IDs and keeps all contextual destinations.
const Folio=preload("res://ui/folio.gd")
const Pause=preload("res://ui/hearth_pause.gd")
const Session=preload("res://core/session.gd")
const Archive=preload("res://core/archive.gd")
const Pages=preload("res://ui/pages.gd")
const Controls=preload("res://ui/controls.gd")
var sheet:=Folio.new()
var selected:="none"
var checks:=0
var failures:=0

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func expect(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<12:printerr("FAIL touch pause ",label)

func settle()->void:
	for i in 5:await process_frame

func tap(button:Button)->void:
	var at:=button.get_global_rect().get_center()
	for down:bool in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=at
		event.global_position=at
		event.pressed=down
		root.push_input(event,true)
		await process_frame
	await settle()

func run()->void:
	var game:=Session.new()
	game.begin(1,1927,0)
	var pages:=Pages.new()
	pages.controls=Controls.new()
	pages.controls.touch=true
	pages.archive=Archive.new("test_pause",true)
	root.size=Vector2i(1280,720)
	root.add_child(sheet)
	sheet.setup(null,null)
	sheet.set_touch_mode(true)
	sheet.selected.connect(func(id:String)->void:selected=id)
	sheet.dismissed.connect(func()->void:selected="dismiss")
	var data:=pages.make(game.s,"pause")
	data.rows.insert(2,game.s.row("go:root:wayglass","Wayglass","","waystone"))
	data.rows.append(game.s.row("go:root:link","Manage lantern","","lantern"))
	data.hearth_place="Haven"
	data.hearth_day=7
	data.hearth_minute=585
	data.hearth_arena=false
	var expected:=["close","go:craft:bag","go:story:journal","do:map","touch_layout"]
	for entry:Dictionary in data.rows:
		if not entry.id in expected:expected.append(entry.id)
	sheet.open_panel("root:pause",data,1.)
	await settle()
	if not sheet.book is Pause.Sheet:
		expect(false,"touch pause opens")
		quit(1)
		return
	var panel:=sheet.book as Pause.Sheet
	expect(panel.location.text.contains("HAVEN") and panel.location.text.contains("DAY 7") and panel.location.text.contains("09:45"),"correct time")
	expect(sheet.rows.map(func(b:Button)->String:return b.get_meta("id"))==expected,"shortcut order and all original destinations")
	expect(not sheet.footer.visible,"no repeated instructions")
	for i in 5:
		var b:=sheet.rows[i]
		expect(sheet.scroll.get_global_rect().encloses(b.get_global_rect()),"first view contains "+expected[i])
		await tap(b)
		expect(selected==expected[i],"real button emits "+expected[i])
	await tap(panel.more)
	expect(sheet.scroll.scroll_vertical>0 and panel.more.text=="Main","more jumps to Journey actions")
	for i in range(5,sheet.rows.size()):
		var b:=sheet.rows[i]
		sheet.scroll.ensure_control_visible(b)
		await settle()
		await tap(b)
		expect(selected==expected[i],"additional choice "+expected[i])
	await tap(panel.more)
	expect(sheet.scroll.scroll_vertical==0,"back to main choices")
	await tap(panel.back)
	expect(selected=="dismiss","upper close button")
	sheet.message("Record 01 saved and checked.")
	await settle()
	expect(sheet.footer.visible and sheet.footer.text.contains("saved"),"save status retained")
	sheet.message("")
	await settle()
	expect(not sheet.footer.visible,"message cleared")
	for canvas:Vector2 in [Vector2(640,360),Vector2(1660,720),Vector2(720,1100),Vector2(1280,720)]:
		for factor in [1.,2.]:
			sheet.close()
			sheet.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
			sheet.size=canvas
			sheet.open_panel("root:pause",data,factor)
			await settle()
			panel=sheet.book as Pause.Sheet
			var safe:=Rect2(Vector2.ZERO,canvas)
			expect(safe.encloses(sheet.scroll.get_rect()),"scroll bounds "+str(canvas))
			expect(safe.encloses(panel.back.get_rect()) and safe.encloses(panel.more.get_rect()),"header bounds "+str(canvas))
			expect(not panel.heading.get_rect().intersects(panel.more.get_rect()),"heading clear "+str(canvas))
			for b:Button in sheet.rows:
				sheet.scroll.ensure_control_visible(b)
				await settle()
				expect(b.size.y>=48 and b.size.x>=48,"touch target "+b.accessibility_name)
				expect(sheet.scroll.get_global_rect().has_point(b.get_global_rect().get_center()),"accessible by scrolling "+b.accessibility_name)
	sheet.close()
	var combat:=pages.make(game.s,"pause")
	combat.hearth_arena=true
	combat.rows=[game.s.row("close","Resume"),game.s.row("save","Save game"),game.s.row("page:withdraw","Withdraw from the arena"),game.s.row("page:settings","Settings"),game.s.row("page:quit","Return to title")]
	sheet.open_panel("root:pause",combat,1.)
	await settle()
	expect(sheet.rows.size()==combat.rows.size(),"arena keeps only legal actions")
	sheet.queue_free()
	await process_frame
	print("Touch pause ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
