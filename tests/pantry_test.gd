extends SceneTree
## No disk required. Decode the same state dictionary that the archive validates.
const Field = preload("res://view/field.gd")
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Pantry = preload("res://craft/pantry.gd")
const Scene = preload("res://pilgrimage3d/pantry.gd")
const Stock = preload("res://craft/stock.gd")
const Book = preload("res://craft/book.gd")
var game := Session.new()
var pantry := Pantry.new()
var scene := Scene.new()
var checks := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL pantry ",label)

func token() -> String:
	return ":%d:%d"%[Pantry.serial(game.s),game.s.day]

func command(request: String) -> bool:
	return pantry.act(game.s,request+token())=="page:store"

func has(page: String,id: String) -> bool:
	for row: Dictionary in pantry.panel(game.s,page).rows:
		if row.id==id: return true
	return false

func run() -> void:
	var unused := Scene.new()
	check(unused._drawer==null and unused._flies==null,"inactive larders hold no detached nodes")
	unused.free()
	root.add_child(scene)
	game.begin(1,317,1)
	var s := game.s
	check(not Pantry.available(s),"field rejects pantry")
	game.enter("home")
	check(not Pantry.available(s),"doorway is too far")
	s.pos = Vector2(-4,1)
	var legacy := var_to_bytes([s.flags,s.bag,s.social,s.craft])
	check(Pantry.available(s) and has("store","page:put:cold") and has("store","page:put:shelf"),"cold and shelf visible")
	pantry.day(s)
	scene.sync(s,true,0.016,true)
	check(not s.flags.has("pantry") and legacy==var_to_bytes([s.flags,s.bag,s.social,s.craft]),"legacy inspection has no cost")
	check(s.trade({},{"apple":2,"fish":4,"berry":17,"stew@2":2}),"supplies")
	var old_hero := var_to_bytes(s.craft.gear)
	var old_tavern := var_to_bytes(s.social.inn)
	var bag := s.bag.duplicate(true)
	for id: String in ["put:shelf:wood:1","put:cold:sword:1","put:shelf:stew@5:1","put:shelf:fish:0","put:cold:fish:-5","put:ice:apple:1","put:cold:fish:12","take:01","seal:-1","chill:999","put:shelf:herb:1:9"]:
		check(not command(id) and s.bag==bag and not s.flags.has("pantry"),"rejected "+id)
	check(has("put:cold","put:cold:fish:4"+token()),"small batch")
	check(has("put:shelf","put:shelf:berry:12"+token()),"capped batch")
	var action := "put:shelf:stew@2:2"+token()
	check(pantry.act(s,action)=="page:store" and s.count("stew@2")==0,"graded stew moved")
	check(pantry.act(s,action)=="" and s.flags.pantry.lots.size()==1,"stale deposit")
	check(has("store","page:lot:0"+token()) and has("lot:0"+token(),"chill:0"+token()),"inspect")
	check(command("put:cold:fish:4"),"fish chilled")
	check(command("put:shelf:apple:1"),"fruit on shelf")
	check(command("put:shelf:berry:12"),"batch cap")
	check(not command("put:shelf:apple:1") and s.count("apple")==1,"full shelf rejects")
	var lots: Array = s.flags.pantry.lots
	check(lots[0].until==4 and lots[1].until==9,"freshness by area")
	var herbs := s.count("herb")
	check(command("seal:0") and lots[0].until==0 and s.count("herb")==herbs-1,"preserve exact cost")
	check(not command("seal:0") and s.count("herb")==herbs-1,"cannot double seal")
	check(command("chill:3") and lots[3].until==9 and not command("chill:3"),"one cold extension")
	var before := s.bag.duplicate(true)
	var stale := "take:2"+token()
	s.day=3
	pantry.day(s)
	check(lots[2].warned and not lots[2].spoiled and not lots[1].warned,"advance warning")
	var notes:=s.messages.size()
	pantry.day(s)
	check(notes==s.messages.size() and pantry.act(s,stale)=="","warning once and stale ID")
	check(s.bag==before and old_tavern==var_to_bytes(s.social.inn),"only opted in lots affected")
	s.day=4
	pantry.day(s)
	check(lots[2].spoiled and not lots[0].spoiled and not lots[1].spoiled,"third night")
	check(not command("take:2") and not command("all:2") and not command("seal:2") and not command("chill:2"),"spoiled goods cannot be recovered")
	check(scene.visible and scene.get_child_count()<10,"bounded larder draw hosts")
	scene.sync(s,true,0.1,false)
	check(scene._flies.multimesh.visible_instance_count==3 and scene._items[1].mesh==Scene._prepared("spoiled"),"spoilage visible")
	var visual := var_to_bytes([s.bag,s.craft,s.social,s.flags])
	var first_time:=scene._clock
	for i in 60: scene.sync(s,true,1.0/60,false)
	check(first_time!=scene._clock and scene._drawer.position.z==0.0,"ice drawer slides while paused")
	scene.sync(s,true,0.1,true)
	var still:=scene._elapsed
	for i in 8: scene.sync(s,true,0.1,true)
	check(still==scene._elapsed and scene._clock==0,"reduced motion")
	check(visual==var_to_bytes([s.bag,s.craft,s.social,s.flags]),"inspection has no gameplay effects")
	var seed:=s.count("seed")
	var compost:="compost:2"+token()
	check(pantry.act(s,compost)=="page:store" and pantry.act(s,compost)=="" and s.count("seed")==seed+1,"compost once")
	scene.sync(s,true,0.0,true)
	check(scene._flies.multimesh.visible_instance_count==0,"flies leave")
	s.day=9
	pantry.day(s)
	check(lots[1].spoiled and not lots[0].spoiled,"cold buys five nights")
	s.day=112
	pantry.day(s)
	check(not Pantry.spoiled(s,lots[0]),"seal survives seasons")
	check(command("take:0") and s.count("stew@2")==1 and lots[0].n==1,"single graded withdrawal")
	var chest: Dictionary = s.craft.chests.duplicate(true)
	var old := s.bag.duplicate()
	s.bag.erase("stew@2")
	var fill := 99*(Stock.CAPACITY-Stock.slots(s.bag))
	s.bag["stone"]+=fill
	check(not command("all:0") and lots[0].n==1 and chest==s.craft.chests,"full pack cannot delete food")
	s.bag.assign(old)
	check(command("all:0") and s.count("stew@2")==2,"restock after making space")
	check(old_hero==var_to_bytes(s.craft.gear),"preserves gear")
	var vault := Archive.new()
	var source := {}
	for key: String in vault._types: source[key]=s.get(key)
	var stored: Dictionary = bytes_to_var(var_to_bytes(source))
	check(vault._valid(stored,s.slot) and stored.flags.pantry==s.flags.pantry,"archive accepts pantry")
	s.flags.pantry = {"serial":2,"lots":[{"id":"sword"}]}
	check(not command("take:0") and Pantry.data(s).is_empty(),"malformed records fail closed")
	game.begin(2,970,1)
	game.enter("home")
	game.s.pos=Vector2(-4,1)
	scene.sync(game.s,true,0.03,false)
	check(not game.s.flags.has("pantry") and not scene._items[0].visible and scene._flies.multimesh.visible_instance_count==0,"record isolation")
	scene.sync(game.s,false,0.03,false)
	check(not scene.visible,"close larder")
	for key: String in Pantry.PRODUCE+Book.MEALS.keys():
		var art:=Scene._prepared(key)
		check(art!=null and art.get_surface_count()==1 and art.get_aabb().size.length()>0.1,"meshes "+key)
	_integrated()
	scene.free()
	print("Kitchen larder ",checks," checks, ",failed," failures")
	quit(1 if failed else 0)

func _integrated() -> void:
	var s:=game.s
	var panel:=game.craft.panel(s,"chest")
	check(panel.rows.any(func(row: Dictionary)->bool: return row.id=="go:pantry:store"),"open from cedar chest")
	check(game.modules.get("pantry")==game.pantry,"module route")
	check(game.pantry.act(s,"put:shelf:carrot:1"+token())=="page:store","route deposits one carrot")
	game.advance(2*1440)
	check(s.flags.pantry.lots[0].warned and not s.flags.pantry.lots[0].spoiled,"world calendar warns")
	game.advance(1440)
	check(s.flags.pantry.lots[0].spoiled,"world calendar spoils")
	var field:=Field.new()
	field.use_3d = true
	root.add_child(field)
	field.bind(game.world,null,game.combat,game.craft,game.puzzle,game.cache_collected)
	field.pantry_open=true
	field.kitchen_dt=0.025
	field.interaction_center = root.get_visible_rect().size*Vector2(0.23,0.5)
	field.refresh(s,{},"",Vector2i.ZERO,true,false)
	var view:=field._scene
	check(view._pantry.visible and not view._cast.hero.visible and not view._objects.chest.node.visible,"cabinet replaces closed chest")
	check(view.camera.unproject_position(Vector3(-5,1.05,1)).distance_to(field.interaction_center)<0.25,"larder is centered in the free area")
	for item: MeshInstance3D in view._pantry._items:
		var center:=view.camera.unproject_position(item.global_position)
		check(center.x>0.0 and center.x<field.interaction_center.x*2.0 and center.y>0.0 and center.y<field.interaction_center.y*2.0,"all shelves in view")
	field.pantry_open=false
	field.refresh(s,{},"",Vector2i.ZERO,true,false)
	check(not view._pantry.visible and view._cast.hero.visible and view._objects.chest.node.visible,"hero and chest restored")
	check(s.trade({},{"stew@2":5}),"quality stock for restock")
	check(command("put:cold:stew@2:1") and command("put:shelf:stew@2:4"),"two matching batches")
	check(command("seal:1"),"seal one batch")
	var before := s.bag.duplicate()
	var fill := 99*(Stock.CAPACITY-Stock.slots(s.bag))
	s.bag["stone"]+=fill
	check(not command("restock:all") and s.flags.pantry.lots.size()==3 and s.count("stew@2")==0,"bulk collection is atomic")
	s.bag.assign(before)
	var restock := "restock:all"+token()
	check(has("store",restock) and game.pantry.act(s,restock)=="page:store","restock action reachable")
	check(s.flags.pantry.lots.size()==1 and s.flags.pantry.lots[0].spoiled and s.count("stew@2")==5,"preserve grade and leave compost")
	check(game.pantry.act(s,restock)=="" and s.count("stew@2")==5,"stale bulk action cannot duplicate")
	field.free()
