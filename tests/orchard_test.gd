extends SceneTree
## In-memory session only. No file saves or synthetic user directories.
const Orchard = preload("res://journey/orchard.gd")
const View = preload("res://pilgrimage3d/orchard.gd")
const Hero = preload("res://pilgrimage3d/hero.gd")
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Nutrition = preload("res://journey/nutrition.gd")
const Icons = preload("res://icons/icons.gd")
const Nodes = preload("res://journey/nodes.gd")
const TREE := Vector2i(-10,6)
const HERE := Vector2(-9,6)
var game := Session.new()
var errors := 0
var count := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	count+=1
	if not ok:
		printerr("FAIL orchard ",label)
		errors+=1

func run() -> void:
	var layouts := {}
	var farm: Array = Orchard.FARM + Orchard.POND
	var empty := 0
	for world_seed: int in 512:
		var pattern := 0
		for p: Vector2i in farm:
			pattern = pattern*2+int(Orchard.bears(world_seed,p,0))
		layouts[pattern] = true
		if pattern==0: empty+=1
	check(empty==0 and layouts.size()>30,"fruit trees vary across 512 Haven seeds")
	game.begin(1,1927,1)
	var s := game.s
	s.pos = HERE
	s.facing=Vector2.LEFT
	var options := game.candidates()
	check(options.size()>=2 and options[0].id=="apple" and options[0].kind=="fruit","focus on hanging apples")
	check(options.any(func(a:Dictionary)->bool: return a.id=="tree" and a.p==TREE),"timber action remains available")
	check(Orchard.ripe(s,TREE),"Haven tree ready")
	check(not Orchard.ripe(s,Vector2i(-9,4)),"starter timber tree")
	check(not Orchard.ripe(s,Vector2i(-9,9)),"a fir is never fruiting")
	check(not s.flags.has(Orchard.STAMP),"checking old records has no side effects")
	Orchard.pluck(s,Vector2i(7,4))
	check(s.count("apple")==0,"out of reach")
	var original := s.bag.duplicate()
	for i in 36:
		s.bag[str(i)] = 1
	game.interact(options[0])
	check(s.count("apple")==0 and Orchard.ripe(s,TREE),"full bag keeps fruit on tree")
	s.bag = original
	var view := View.new()
	var hero := Hero.new()
	var camera := Camera3D.new()
	var node := Node3D.new()
	for part: Node in [view,hero,camera,node]:
		root.add_child(part)
	hero.configure(Hero.Appearance.preset(0),false)
	hero.position = Vector3(HERE.x,0,HERE.y)
	hero.rotation.y = -PI*0.5
	camera.look_at_from_position(Vector3(8,9,8),Vector3.ZERO)
	var objects := {TREE:{"p":Vector2(TREE),"tree":true,"node":node,"anchor":{"region":0},"fade":0.0}}
	view.sync(s,objects,false,camera,hero)
	check(view._branches.has(TREE) and view._branches[TREE].visible,"bough present")
	var ripe_mesh: ArrayMesh = view._branches[TREE].mesh
	check(ripe_mesh.get_surface_count()==1,"ripe bough batches all fruit")
	objects[TREE].fade=0.6
	view.sync(s,objects,false,camera,hero)
	check(not view._branches[TREE].visible,"canopy cutaway")
	objects[TREE].fade=0
	game.interact(options[0])
	check(not Orchard.ripe(s,TREE) and s.count("apple")==3 and not Nodes.depleted(s,TREE),"fruit and timber independent")
	check(game.candidates()[0].id=="tree","harvested tree defaults to timber")
	game.interact(options[0])
	check(s.count("apple")==3,"no repeat on stale action")
	var db := Archive.new("test_orchard")
	var fields := {}
	for key: String in db._types:
		fields[key] = s.get(key)
	var restored := db._hydrate(db._encode(s.slot,1,var_to_bytes(fields)),s.slot)
	if restored!=null: game.restore(restored)
	check(restored!=null and restored.count("apple")==3 and not Orchard.ripe(restored,TREE) and not restored.has_meta(Orchard.ACTION),"record retains apples without pending animation")
	game.restore(s)
	for step in 98:
		s.elapsed=step/60.0
		hero.pose(s.elapsed,0.0,"idle",0.0)
		view.sync(s,objects,false,camera,hero)
		if step==18:
			var palm := hero._hands[1].global_transform*Vector3(0,-0.076,0)
			check(view._fall[0].global_position.distance_to(palm)<0.015,"left hand picks apple")
			check(view._branches[TREE].mesh!=ripe_mesh,"fruit removed before pickup")
		if step==50:
			check(view._fall[1].position.y<0.28 and view._fall[1].visible,"second apple lands")
		for apple: MeshInstance3D in view._fall:
			check(apple.transform.is_finite(),"valid airborne transform")
	check(not s.has_meta(Orchard.ACTION) and not view._fall[2].visible,"pickup cleaned")
	check(game.craft.panel(s,"bag").rows.any(func(entry:Dictionary)->bool: return entry.id=="page:uses:apple" and entry.category=="Food"),"pack food tab")
	check(game.craft.panel(s,"uses:apple").rows.front().id=="eat:apple","eat action")
	check(game.craft.act(s,"eat:apple")=="" and s.count("apple")==3,"full pilgrim protected")
	var icon := Icons.new().get_icon("apple")
	check(icon!=null and icon.get_size()==Vector2(24,24),"apple art")
	s.flags.fullness_v1=52.0
	s.hp=60.0
	s.stamina=50.0
	check(Nutrition.quick_item(s)=="apple","quick snack")
	check(game.craft.act(s,"eat:apple")=="back" and s.count("apple")==2 and Nutrition.level(s)==68 and s.hp==66 and s.stamina==54,"one snack heals and feeds")
	check(s.flags.last_meal_item=="apple","animation dispatch")
	s.elapsed+=1.0
	game.advance(1440)
	check(Orchard.ripe(s,TREE),"dawn renews fruit")
	Orchard.pluck(s,TREE)
	view.sync(s,objects,true,camera,hero)
	check(not s.has_meta(Orchard.ACTION) and s.count("apple")==5,"quiet mode instant pickup")
	game.eco.gather(s,TREE,"tree")
	check(Nodes.depleted(s,TREE),"chop still available")
	game.advance(1440)
	check(not Orchard.ripe(s,TREE),"stump carries no fruit")
	game.advance(2880)
	check(Orchard.ripe(s,TREE),"regrown fruit tree")
	for part: Node in [view,hero,camera,node]: part.free()
	print("Orchard ",count," checks, ",errors," failures")
	quit(1 if errors else 0)
