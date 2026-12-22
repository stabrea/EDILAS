extends SceneTree
## Invisible Godot GUI test, no user settings, save files or screenshots touched.
const State = preload("res://core/state.gd")
const Folio = preload("res://ui/folio.gd")
const Icons = preload("res://icons/icons.gd")
const Mark = preload("res://mark/mark.gd")
const Controls = preload("res://ui/controls.gd")
var folio:=Folio.new()
var mark:=Mark.new()
var s:=State.new()
var choice:=""
var failures:=0
var views:=0

func _initialize() -> void:
	_play.call_deferred()

func _check(ok: bool, label: String) -> void:
	if not ok:
		if failures<10:
			push_error(label)
		failures+=1

func _play() -> void:
	root.size=Vector2i(1280,720)
	root.content_scale_size=root.size
	Controls.new().bind()
	root.add_child(folio)
	folio.setup(Icons.new(),RefCounted.new())
	folio.selected.connect(func(id: String)->void: choice=id)
	s.mod_fn=mark.bonus
	s.award_fn=mark.award
	mark.start(s)
	await _page("sheet", 1.0)
	for i: int in 10:
		s.award("combat", 10)
	await _page("sheet", 1.0)
	var press:=InputEventKey.new()
	press.keycode=KEY_1
	press.pressed=true
	folio.shortcut(press)
	_check(choice=="page:stats", "first row shortcut")
	await _page("stats", 1.0)
	folio.shortcut(press)
	_check(choice=="raise:str", "stat shortcut")
	mark.act(s,choice)
	_check(s.mark.stats.str==1,"stat spent")
	s.award("combat",8000)
	mark.act(s,"job:warrior")
	s.award("combat",648)
	s.flags.awakened=true
	s.unlocked=6
	mark.won(s,"harvest")
	s.mode="room"
	s.place="tavern"
	mark.act(s,"unlock:hearth:0")
	mark.act(s,"unlock:hearth:1")
	mark.act(s,"branch:hearth:supper")
	for weapon: String in Mark.Book.WEAPONS:
		s.weapon=weapon
		for i: int in 10:
			s.award("combat",12)
	for factor: float in [1.0,1.5,2.0]:
		for page: String in ["sheet","stats","skills","mastery","stance:sword","imprints","career","daily","store","affinity","board","path:hearth","pacts","pact:frailty","effects","temper:vine","dawn","socket:hearth","stance:axe","stance:crossbow","stance:wand","stance:shield","stance:throwing","stance:whip","stance:claws","stance:scythe","stance:gun","stance:fists","stance:totem","stance:dual"]:
			await _page(page,factor)
	print("MARK FOLIO ", views, " views at 100 / 150 / 200%. Failures ", failures,". Viewport ",folio.size)
	folio.close()
	folio.queue_free()
	await process_frame
	quit(1 if failures else 0)

func _page(name: String, size: float) -> void:
	folio.open_panel("mark:"+name,mark.panel(s,name),size)
	for i: int in 5:
		await process_frame
	views+=1
	_check(folio.book.get_rect().end.y<=folio.size.y,"height "+name)
	_check(folio.book.get_rect().end.x<=folio.size.x,"width "+name)
	_check(folio.scroll.size.y>160.0,"scroll "+name)
	var previous:=-1.0
	for row: Button in folio.rows:
		_check(row.position.y>previous,"overlap "+name)
		_check(row.size.x<=folio.scroll.size.x,"overflow "+name)
		_check(row.get_combined_minimum_size().y<=row.size.y,"clipping "+name)
		previous=row.position.y+row.size.y
	_check(root.gui_get_focus_owner() in folio.rows,"focus "+name)
