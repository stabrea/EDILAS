extends SceneTree
## Exercise the actual crafting and tasting transactions with an in-memory
## pilgrim. Visual time advances while world time and orders are paused.
const Session = preload("res://core/session.gd")
const Scene = preload("res://pilgrimage3d/kitchen_scene.gd")
const Meals = preload("res://pilgrimage3d/kitchen_dishes.gd")
const Recipes = preload("res://craft/book.gd")
const Table = preload("res://kitchen/kitchen.gd")
const Field = preload("res://view/field.gd")
var kitchen := Scene.new()
var game := Session.new()
var checks := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool,label: String) -> void:
	checks+=1
	if not condition:
		printerr("FAIL stove ",label)
		failed+=1

func tick(route: String,n: int=1,quiet: bool=false) -> void:
	for i: int in n:
		kitchen.sync(game.s,game.world,route,1.0/30.0,quiet)

func cmd(prefix: String) -> void:
	var action := "%s:%d"%[prefix,game.s.flags.kitchen.serial]
	game.kitchen.act(game.s,action)
	tick("kitchen:table")

func run() -> void:
	root.add_child(kitchen)
	game.begin(1,1927,1)
	game.enter("home")
	var s := game.s
	s.pos = Vector2(3,-2)
	check(Scene.active(s,"craft:recipes:stove"),"stove selection")
	check(not Scene.active(s,"craft:recipe:iron") and not Scene.active(s,"craft:recipes:brew"),"unrelated stations")
	check(not Scene.active(s,"kitchen:find:0") and not Scene.active(s,"craft:recipes"),"unrelated reading")
	var attempted := "make:stew:1:0:%d"%s.craft.serial
	s.bag.erase("carrot")
	tick("craft:recipe:stew")
	check(kitchen.visible and kitchen.focus==Vector2(4,-3),"farmhouse focus")
	check(kitchen._board.visible and kitchen._board.global_position.distance_to(Vector3(3,0.82,-2))>0.75,"board clears cook")
	var start := kitchen._spoon.transform
	var starting_pos := kitchen._ingredients[0].position
	tick("craft:recipe:stew",10)
	check(kitchen._ingredients[0].position.y > starting_pos.y+0.45,"carrot toss")
	check(kitchen._spoon.transform!=start and kitchen._steam.get_surface_count()==1,"moving paddle and steam")
	game.craft.act(s,attempted)
	tick("craft:recipe:stew",36)
	check(not kitchen._plate.visible and s.count("stew")==0,"no plate without stock")
	check(s.trade({},{"carrot":1,"herb":1}),"supply")
	check(game.craft.act(s,attempted)=="back","stew cooked")
	var final := var_to_bytes([s.bag,s.craft,s.flags,s.xp,s.gold])
	tick("craft:recipes:stove",36)
	check(kitchen._plate.visible and kitchen._plate.mesh==Meals.make("stew"),"finished bowl")
	check(s.count("stew")==1 and var_to_bytes([s.bag,s.craft,s.flags,s.xp,s.gold])==final,"visuals never change economy")
	tick("craft:recipes:stove",1,true)
	var still := kitchen._spoon.transform
	tick("craft:recipes:stove",60,true)
	check(kitchen._spoon.transform==still and kitchen._plate.visible,"reduced motion holds plate")
	tick("")
	check(not kitchen.visible,"return from cooking")
	s.pos = Vector2.ZERO
	check(not Scene.active(s,"craft:recipe:stew"),"no remote stove")
	game.move_to("room","tavern",0)
	s.pos = Vector2(5,-2)
	s.unlocked=6
	s.trade({},{"carrot":24,"berry":24,"egg":24,"fish":24,"meat":24,"herb":24})
	tick("kitchen:table")
	check(kitchen.focus==Vector2(5,-3) and not kitchen._plate.visible,"fresh taproom station")
	for r: int in 7:
		game.kitchen.forage(s,r)
		cmd("begin:%d"%r)
		var dish: String = Table.DISH[r]
		check(kitchen._dish==dish,"regional recipe "+dish)
		for i: int in 3:
			cmd("move:%s"%str(Table.PATTERNS[r])[i])
			check(kitchen._step==(i+1)*2 and not kitchen._plate.visible,"rehearsal stays in pot")
		cmd("plate")
		tick("kitchen:table",1,true)
		check(kitchen._plate.visible and kitchen._plate.mesh==Meals.make(dish),"regional plate "+dish)
	game.move_to("field","",0,1,Vector2(0,-1))
	s.blocks[Vector2i.ZERO]=["floor","stove"]
	s.craft.rot[Vector2i.ZERO]=1
	tick("craft:recipes:stove:0:0")
	check(kitchen.visible and is_equal_approx(kitchen.position.y,0.07),"built raised stove")
	check(kitchen._pot.is_equal_approx(Scene.POT.rotated(Vector3.UP,-PI/2)),"turned range")
	check(not Scene.active(s,"craft:recipes:stove:1:1"),"wrong built stove")
	for id: String in Meals.KINDS:
		check(id in Table.DISH or Recipes.RECIPES.get(id,{}).get("station","")=="stove","known "+id)
		var mesh := Meals.make(id)
		check(mesh==Meals.make(id+"@1") and mesh.get_surface_count()==1,"cached "+id)
		var data := mesh.surface_get_arrays(0)
		check(data[Mesh.ARRAY_INDEX].size()<=8100,"geometry budget "+id)
		var fits := true
		for p: Vector3 in data[Mesh.ARRAY_VERTEX]:
			if not p.is_finite() or p.y< -0.005 or p.y>0.26 or Vector2(p.x,p.z).length()>0.355:
				fits=false
		check(fits,"plate bounds "+id)
	check(kitchen.get_child_count()<=8,"bounded draws")
	_camera()
	kitchen.free()
	print("Stove visuals ",checks," checks, ",failed," failures")
	quit(1 if failed else 0)

func _camera() -> void:
	var field := Field.new()
	field.use_3d=true
	root.add_child(field)
	field.bind(game.world,null,game.combat,game.craft,game.puzzle,game.cache_collected)
	game.move_to("room","home",0,1,Vector2(3,-2))
	field.kitchen_dt=1.0/30.0
	field.interaction_center=root.get_visible_rect().size*Vector2(0.23,0.5)
	field.kitchen_route="craft:recipes:stove"
	field.refresh(game.s,{},"",Vector2i.ZERO,true,false)
	var view := field._scene
	check(view._kitchen.visible,"3D stove board active")
	var center := view.camera.unproject_position(Vector3(4,1,-3))
	check(center.distance_to(field.interaction_center)<0.25,"pot centered in free area")
	var shelf := view.camera.unproject_position(view._kitchen._board.global_position)
	check(shelf.x>0 and shelf.x<2.0*field.interaction_center.x,"shelf in free area")
	var work_fov := view.camera.fov
	check(not view.following,"stove uses the dedicated interaction lens")
	field.kitchen_route=""
	field.refresh(game.s,{},"",Vector2i.ZERO,true,false)
	check(not view._kitchen.visible and view.following and view.camera.fov>work_fov,"return to the wider perspective lens")
	var pilgrim:=view.camera.unproject_position(Vector3(3,view._elevation,-2))
	check(pilgrim.distance_to(view.size*.5)<.1,"after browsing, follow the pilgrim again")
	field.free()
