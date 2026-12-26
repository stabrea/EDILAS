extends SceneTree
## Simulated clicks on the actual Folio, including scroll/focus and hidden costs.
const Folio=preload("res://ui/folio.gd")
const Session=preload("res://core/session.gd")
const Dialogue=preload("res://ui/hearth_dialogue.gd")
const Memory=preload("res://community/memories.gd")
const Post=preload("res://community/porch_post.gd")
var checks:=0
var failures:=0
var page:=Folio.new()
var game:=Session.new()
var selected:=""
var closed:=false

func check(ok:bool,label:String)->void:
	checks+=1
	if ok:return
	failures+=1
	if failures<14:printerr("FAIL dialogue ",label)

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func settle()->void:
	for i in 4:await process_frame

func press(button:Control)->void:
	var center:=button.get_global_rect().get_center()
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		e.pressed=down
		e.position=center
		e.global_position=center
		root.push_input(e,true)
		await process_frame
	await settle()

func present(route:String,data:Dictionary,scale_factor:float=1.5)->void:
	selected=""
	closed=false
	check(Dialogue.accepts(route,data),route+" planned")
	page.open_panel(route,data,scale_factor)
	await settle()
	check(page.book is Dialogue,route+" uses spoken view")
	check(page.rows.size()==data.rows.size(),route+" complete choices")
	check(page.scroll.get_parent()!=null,"reply scroll")
	for i in page.rows.size():
		check(page.rows[i].get_meta("id")==data.rows[i].id,"option token preserved")
		check(page.rows[i].accessibility_description==data.rows[i].get("detail",""),"cost preserved")
	var d:=page.book as Dialogue
	if not d:return
	check(d.get_rect().end.y<=page.size.y+.1 and d.position.y>=0,"in bounds "+route)
	check(not d._words.get_global_rect().intersects(page.scroll.get_global_rect()),"text and choice areas separate")
	check(page.get_global_rect().encloses(d._close.get_global_rect()),"close reachable")
	check(not d._words.get_global_rect().intersects(d._advance.get_global_rect()),"advance clear of text")
	var f:=d._words.get_theme_font("font")
	var pt:=d._words.get_theme_font_size("font_size")
	for beat:String in d._pages:
		var lines:=beat.split("\n")
		check(lines.size()<=2,"two-line limit")
		for line:String in lines:
			check(f.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x<=d._words.size.x+1,"line fits "+line)
	check("".join(d._pages).replace("\n","").replace(" ","")==d._text.replace("\n","").replace(" ",""),"no lost words "+route)
	check(d._entry.get_child(-1).text==str(data.body),"long read")
	if d.pages_left()>0:
		check(not page.scroll.visible,"no hidden choice before reading")
		var key:=InputEventKey.new()
		key.keycode=KEY_1
		key.pressed=true
		check(page.shortcut(key) and selected.is_empty(),"number waits for replies")

func replies()->void:
	var d:=page.book as Dialogue
	if not d:return
	while d.pages_left()>0:d.next_page()
	await settle()
	check(not d._advance.visible and page.scroll.is_visible_in_tree(),"reply state")
	for item:Button in page.rows:
		page.scroll.ensure_control_visible(item)
		await settle()
		check(item.size.x>=92 and item.size.y>=92,"touch target "+item.name)
		check(page.scroll.get_global_rect().has_point(item.get_global_rect().get_center()),"reachable "+item.name)

func run()->void:
	root.size=Vector2i(1280,720)
	game.begin(1,1927,0)
	var s:=game.s
	root.add_child(page)
	page.setup(null,null)
	page.set_touch_mode(true)
	page.selected.connect(func(id:String):selected=id)
	page.dismissed.connect(func():closed=true)
	await present("story:intro",game.story.panel(s,"intro"))
	var d:=page.book as Dialogue
	if not d:
		quit(1)
		return
	var n:=d.pages_left()
	await press(d._speech)
	check(d.pages_left()==n-1,"tap to read")
	await press(d._journal)
	check(d._reader.visible,"open full entry")
	await press(d._close)
	check(not d._reader.visible and d.pages_left()==n-1 and not closed,"back to same beat")
	await press(d._previous)
	check(d.pages_left()==n,"read previous")
	await press(d._advance)
	check(d.pages_left()==n-1 and selected.is_empty(),"advance never chooses")
	await replies()
	await press(page.rows[1])
	check(selected=="page:rescue","Marcus rescue")
	await present("story:rescue",game.story.panel(s,"rescue"))
	await replies()
	await press(page.rows[1])
	check(selected=="rescue:spoon","spoon memory")
	for route:String in ["ember","water","arrival:0"]:
		await present("story:"+route,game.story.panel(s,route))
		await replies()
	await present("social:post",Post.panel(s))
	check(page.book._who.text=="Neri","post identity")
	s.pos=Vector2(7,1)
	s.social.bonds.garrett=500
	await present("social:memory:garrett:garrett",Memory.panel(s,"garrett","garrett"))
	await replies()
	check(page.book._who.text=="Garrett" and page.book._role.text=="BLACKSMITH","speaker and role")
	page.scroll.scroll_vertical=0
	await settle()
	await press(page.rows[0])
	check(selected=="remember:garrett:garrett:0","real hinge reply")
	for dims:Vector2i in [Vector2i(1280,720),Vector2i(1280,1140),Vector2i(1680,720),Vector2i(720,1280)]:
		root.size=dims
		await settle()
		for scale_factor:float in [1.,1.5,2.]:
			await present("social:npc:garrett",game.social.panel(s,"npc:garrett"),scale_factor)
			await replies()
			await press(page.rows[-1])
			check(selected=="close","last scroll item")
			await present("story:water",game.story.panel(s,"water"),scale_factor)
			await replies()
			check(page.book.scene_center().y<page.book.position.y,"well above text")
	await present("social:forge",game.social.panel(s,"forge"))
	await press(page.book._close)
	check(closed,"close panel")
	check(not Dialogue.accepts("story:journal",game.story.panel(s,"journal")),"journal stays distinct")
	page.queue_free()
	await process_frame
	print("Hearth dialogue ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
