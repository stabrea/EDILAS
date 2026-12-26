extends SceneTree
## Exercise real story destinations and both projections without opening a record.
const Field = preload("res://view/field.gd")
const Session = preload("res://core/session.gd")
const Actors = preload("res://actors/actors.gd")
var checks := 0
var failures := 0

func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL beacon ",reason)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	var game := Session.new()
	var field := Field.new()
	root.add_child(field)
	field.bind(game.world,Actors.new(),game.combat,game.craft,game.puzzle,game.cache_collected)
	for mode: bool in [false,true]:
		game.begin(1,1927,1,null,mode)
		if mode:game.s.pos=Vector2(game.world.lookup("home").p)+Vector2(0,5)
		field.use_3d = mode
		var house := game.world.lookup(game.story.target(game.s))
		game.s.facing=game.s.pos.direction_to(Vector2(house.p)+Vector2(0,1.58))
		field.orbit.reset_view(true)
		field.refresh(game.s,{},"",Vector2i.ZERO,true,true)
		field.set_guidance(house,true)
		var mark := field._marker_layout()
		check(mark.get("label") == "Farmhouse","opening target")
		check(mark.get("foot") == field.interaction_point(house) and mark.get("foot") != field.project(house.p),"door anchor")
		await process_frame
		game.s.story.ember = true
		game.s.pos=Vector2.ZERO
		var well := game.world.lookup(game.story.target(game.s))
		game.s.facing=game.s.pos.direction_to(Vector2(well.p))
		field.orbit.reset_view(true)
		field.set_guidance(well,true,2.0)
		field.refresh(game.s,game.world.lookup("marcus"),"",Vector2i.ZERO,true,false)
		mark = field._marker_layout()
		check(mark.get("label") == "Well" and mark.get("foot") == field.project(well.p),"well survives a different selection")
		check(mark.selected == field.interaction_point(game.world.lookup("marcus")) and not mark.get("combined",true),"selected resident")
		check(field.get_viewport_rect().encloses(mark.rect),"label fits at large text")
		await process_frame
		game.s.pos = Vector2(well.p)+Vector2.DOWN
		game.s.facing=Vector2.UP
		field.orbit.reset_view(true)
		field.refresh(game.s,well,"",Vector2i.ZERO,true,true)
		mark = field._marker_layout()
		check(mark.get("combined",false) and mark.selected == mark.foot,"one marker on arrival")
		await process_frame
		field.set_guidance({},false)
		check(field._marker_layout().is_empty() and not field._selection_visible(),"no marks behind a sheet")
		field.set_guidance(well,true)
		game.s.pos = Vector2(30,0)
		field.refresh(game.s,{},"",Vector2i.ZERO,true,true)
		check(not field._marker_layout().has("rect"),"no detached offscreen title")
		game.s.pos = Vector2.ZERO
		game.s.story.water = true
		field.set_guidance(game.world.lookup(game.story.target(game.s)),true)
		field.refresh(game.s,well,"",Vector2i.ZERO,true,true)
		check(field._marker_layout().get("label","") != "Well","story progress clears well objective")
		field.refresh(game.s,well,"floor",Vector2i(1,0),true,true)
		check(field._marker_layout().is_empty(),"construction preview stays clear")
	var bounds := Rect2(0,0,1280,720)
	var hero := bounds.get_center()
	for foot: Vector2 in [Vector2(1,1),Vector2(1279,719),Vector2(650,495),Vector2(640,292)]:
		var mark := field._waypoint.layout({"id":"well"},foot,140,Vector2.INF,hero,bounds,2.0)
		check(bounds.encloses(mark.rect) and mark.foot == foot,"edge adjustment retains the anchor")
		check(not mark.rect.intersects(Rect2(hero-Vector2(30,90),Vector2(60,98))),"keep the player's face clear")
	var at := Vector2(965,520)
	var initial := field._waypoint.layout({"id":"well"},at,120,at,hero,bounds,1.5)
	var busy: Array[Rect2] = [initial.rect]
	var alternate := field._waypoint.layout({"id":"well"},at,120,at,hero,bounds,1.5,busy)
	check(not alternate.rect.intersects(initial.rect),"title clears the touch button")
	check(alternate.foot==at and alternate.combined,"new label keeps the physical well anchor")
	for x:float in [545.0,735.0]:
		var p:=Vector2(x,292.0)
		var fire:=field._waypoint.layout({"id":"hearth"},p,77,p,hero,bounds,1.5)
		check(fire.side and not fire.rect.intersects(Rect2(p-Vector2(70,96),Vector2(140,100))),"hearth stays visible")
		check(not fire.rect.intersects(Rect2(hero-Vector2(44,109),Vector2(88,127))),"face remains readable")
	field.queue_free()
	await process_frame
	print("Well beacon ", checks," checks, ",failures," failures")
	quit(1 if failures else 0)
