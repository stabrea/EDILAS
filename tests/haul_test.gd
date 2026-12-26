extends SceneTree
## Receipts are transient feedback and never create another trade.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Nodes = preload("res://journey/nodes.gd")
const Home = preload("res://craft/home.gd")
const Haul = preload("res://pilgrimage3d/haul.gd")
const Meshes = preload("res://pilgrimage3d/haul_mesh.gd")
const TREE := Vector2i(-9,4)
var game := Session.new()
var display := Haul.new()
var lens := Camera3D.new()
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",message)

func step(dt: float, reduced: bool = false) -> void:
	game.s.elapsed += dt
	display.sync(game.s,reduced,lens)

func run() -> void:
	root.add_child(display)
	root.add_child(lens)
	lens.look_at_from_position(Vector3(1,1,1),Vector3.ZERO)
	var max_triangles := 0
	for id: String in Meshes.KINDS:
		var mesh := Meshes.item(id)
		check(mesh.get_surface_count()==1 and mesh==Meshes.item(id),"cached one-surface model "+id)
		var arrays := mesh.surface_get_arrays(0)
		max_triangles = maxi(max_triangles,arrays[Mesh.ARRAY_INDEX].size()/3)
		for vertex: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			if not vertex.is_finite() or vertex.length()>0.55:
				check(false,"invalid "+id)
				break
		check(mesh.get_aabb().size.length()>0.1,"visible model "+id)
	check(max_triangles<=600,"geometry budget")
	game.begin(1,1927,1)
	var s := game.s
	s.pos = Vector2(-8,4)
	var start := s.count("wood")
	var haul := Nodes.harvest(s,TREE,"tree")
	var cut := game.eco.timber
	cut.use(game,{"kind":"resource","id":"tree","p":TREE})
	cut.step(game,0.43)
	check(not s.has_meta(Nodes.HAUL),"no award on first swing")
	cut.step(game,0.71)
	check(s.count("wood")==start+haul.wood and s.has_meta(Nodes.HAUL),"wood awarded on final impact")
	var archive := Archive.new("test_haul")
	var fields := {}
	for key: String in archive._types:
		fields[key] = s.get(key)
	var restored := archive._hydrate(archive._encode(s.slot,1,var_to_bytes(fields)),s.slot)
	check(restored!=null and not restored.has_meta(Nodes.HAUL) and restored.count("wood")==s.count("wood"),"memory archive retains timber, no pending pickup")
	var durable := var_to_bytes([s.bag,s.flags,s.depleted,s.stamina,s.mark,s.xp,s.blocks])
	step(0.0)
	check(display._used==0 and not s.has_meta(Nodes.HAUL),"tree falls before logs appear")
	step(0.64)
	check(display._used>0,"logs begin")
	step(0.18)
	var peak := display._stock[0].position
	check(peak.y>0.8,"ballistic launch")
	check(display._used==haul.wood,"actual timber count")
	step(0)
	check(display._stock[0].position==peak,"paused arc frozen")
	step(0.32)
	check(display._stock[0].position.y<0.3 and display._painting,"lands with glint")
	var contact:=display._stock[0].position
	var size:=display._stock[0].scale.x
	step(0.37)
	var settled:=display._stock[0]
	check(settled.visible and is_equal_approx(settled.position.x,contact.x) and is_equal_approx(settled.position.z,contact.z) and settled.position.y<=contact.y and settled.scale.x<size,"credited debris settles and fades at the impact site")
	step(0.6)
	check(display._items.is_empty() and display._used==0 and not display._painting,"pool released")
	game.interact({"kind":"resource","id":"tree","p":TREE})
	check(not s.has_meta(Nodes.HAUL),"no replay on depleted node")
	check(var_to_bytes([s.bag,s.flags,s.depleted,s.stamina,s.mark,s.xp,s.blocks])==durable,"effects do not alter game")
	s.pos = Vector2(0,6)
	s.stamina = 0
	game.eco.gather(s,Vector2i(1,6),"bush")
	check(not s.has_meta(Nodes.HAUL),"failed trade creates no fruit")
	s.stamina = 100
	game.eco.gather(s,Vector2i(1,6),"bush")
	step(0.25,true)
	var berry := display._stock[0].transform
	step(0.5,true)
	check(display._stock[0].mesh==Meshes.item("berry") and display._stock[0].transform==berry,"reduced motion keeps fruit still")
	game.move_to("room","home",0)
	step(0.01)
	check(display._used==0,"receipt clears across rooms")
	game.move_to("field","",0,1,Vector2(7,3))
	s.stamina=100.0
	game.eco.gather(s,Vector2i(8,3),"ore")
	step(0.26)
	check(s.count("ore")>=2 and display._items.any(func(piece: Dictionary)->bool: return piece.id=="ore"),"actual ore collection")
	check(s.count("stone")>=2 and display._items.any(func(piece: Dictionary)->bool: return piece.id=="stone"),"stone by-product")
	step(0.345)
	check(display._stock[0].transform.origin.y<0.20,"stone rests on the ground")
	game.begin(2,3227,1)
	s = game.s
	var garden := Vector2i(1,0)
	s.craft.plots[garden] = {"stage":2,"amount":2,"crop":"carrot","wet":true}
	var count := s.count("carrot")
	Home.garden(s,garden,"harvest")
	check(s.count("carrot")==count+2,"real garden harvest")
	step(0.3)
	check(display._used==3,"two carrots and a seed")
	check(display._stock[1].mesh==Meshes.item("seed"),"show returned seed")
	game.begin(3,3227,1)
	step(0.25)
	check(display._used==0,"no cross-record ghosts")
	s = game.s
	for i in 20:
		Nodes.receipt(s,Vector2i.ZERO,"ore",{"ore":5,"stone":3,"crystal":1})
	check(s.get_meta(Nodes.HAUL).size()==3,"burst queue bounded when not rendered")
	step(0.26)
	check(display._stock.size()<=Haul.MAX_MODELS and display._used==Haul.MAX_MODELS,"model pool bounded")
	check(display._items.any(func(piece: Dictionary)->bool: return piece.id=="crystal"),"ore retains rare by-product")
	step(1.5)
	check(display._items.is_empty() and display._used==0,"pool cleaned after large burst")
	Nodes.receipt(s,Vector2i.ZERO,"fish",{"fish":1})
	check(not s.has_meta(Nodes.HAUL),"no second fish during landing animation")
	print("Harvest ",checks," checks, ",failures," failures, peak mesh ",max_triangles," triangles")
	lens.free()
	display.free()
	quit(1 if failures else 0)
