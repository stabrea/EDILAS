extends SceneTree
## Real nodes and models on an isolated game state. No saves or profile I/O.
const Session=preload("res://core/session.gd")
const Nodes=preload("res://journey/nodes.gd")
const Fish=preload("res://journey/fishing.gd")
const Homes=preload("res://craft/home.gd")
const Haul=preload("res://pilgrimage3d/haul.gd")
const Block=preload("res://pilgrimage3d/blockart.gd")
const TREE:=Vector2i(-9,4)
const ORE:=Vector2i(8,3)
var game:=Session.new()
var checks:=0
var failures:=0

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	run.call_deferred()

func verify(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		printerr("FAIL harvest ",what)
		failures+=1

func run()->void:
	_tools()
	_debris()
	_baskets()
	print("Harvest logic ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func _tools()->void:
	game.begin(1,1927,1)
	var s:=game.s
	var ordinary:={}
	for id:String in ["tree","ore","bush","herb","mushroom"]:
		ordinary[id]=Nodes.harvest(s,ORE,id)
	var fish:=Fish._haul(s,{"species":"pike"})
	verify(s.trade({},{"prospector_pick":2}),"two picks in pack")
	for id:String in ordinary:
		var expected:Dictionary=ordinary[id].duplicate()
		if id=="ore":expected.ore+=1
		verify(Nodes.harvest(s,ORE,id)==expected,"pick domain "+id)
	verify(Fish._haul(s,{"species":"pike"})==fish,"no bonus fish")
	s.modifiers["yield"]=2.
	verify(Nodes.harvest(s,ORE,"bush").berry==ordinary.bush.berry+2,"broad harvest skill applies")
	verify(Fish._haul(s,{"species":"pike"}).fish==fish.fish+2,"skill applies to fish")
	s.pos=Vector2(7,3)
	var qty:=s.count("ore")
	game.eco.gather(s,ORE,"ore")
	game.eco.gather(s,ORE,"ore")
	verify(s.count("ore")==qty+ordinary.ore.ore+3,"single claim, pick and yield once")

func _debris()->void:
	var poses:Array=[]
	var display:=Haul.new()
	var camera:=Camera3D.new()
	root.add_child(camera)
	root.add_child(display)
	for axis:Vector3 in [Vector3.RIGHT,Vector3.BACK,Vector3.LEFT]:
		game.begin(1,1927,1)
		var s:=game.s
		s.pos=Vector2(-8,4)
		var start:=s.count("wood")
		var earned:int=Nodes.harvest(s,TREE,"tree").wood
		game.eco.timber.use(game,{"kind":"resource","id":"tree","p":TREE})
		game.eco.timber.step(game,1.13)
		verify(s.count("wood")==start+earned,"wood credited once at impact")
		camera.look_at_from_position(axis+Vector3.UP,Vector3.ZERO)
		s.facing=Vector2.DOWN
		display.sync(s,false,camera)
		var land:Array=[]
		for piece:Dictionary in display._items:
			land.append(piece.land)
			verify(piece.land.x<TREE.x,"wood follows actual fall")
		verify(not land.is_empty(),"visible impact")
		if poses.is_empty():poses=land
		else:verify(poses==land,"camera-independent landing")
		s.elapsed+=.74*.78+.65
		display.sync(s,false,camera)
		var before:=display._stock[0].position
		var scale0:=display._stock[0].scale.x
		s.pos+=Vector2(.4,-.4)
		camera.rotation.y+=2.
		s.elapsed+=.21
		display.sync(s,false,camera)
		var end:=display._stock[0].position
		verify(is_equal_approx(end.x,before.x) and is_equal_approx(end.z,before.z) and end.y<=before.y,"no return flight to moving player")
		verify(display._stock[0].scale.x<scale0,"impact fades in place")
		s.elapsed+=1.
		display.sync(s,false,camera)
		verify(display._used==0 and s.count("wood")==start+earned,"no loose loot and no extra credit")
	var s:=game.s
	game.eco.timber.step(game,1.)
	s.pos=Vector2(-8,4)
	s.blocks[TREE+Vector2i.LEFT]=["wall"]
	Nodes.receipt(s,TREE,"tree",{"wood":4})
	display.sync(s,false,camera)
	for piece:Dictionary in display._items:
		verify(piece.land.x>=TREE.x-.35,"entire fragment stops before wall")
	s.elapsed+=2.
	var path:=Vector2i(1,0)
	s.pos=Vector2(2,0)
	s.blocks[Vector2i.ZERO]=["floor"]
	Nodes.receipt(s,path,"tree",{"wood":1})
	display.sync(s,false,camera)
	verify(display._items.size()==1 and is_equal_approx(display._items[0].land.y,.076),"raised boards support the fragment")
	s.elapsed+=2.
	s.blocks[TREE]=["garden"]
	Nodes.receipt(s,TREE,"garden",{"herb":2,"seed":1})
	display.sync(s,false,camera)
	for piece:Dictionary in display._items:
		verify(is_equal_approx(piece.land.y,.163),"raised garden soil supports flecks")
	display.free()
	camera.free()

func _baskets()->void:
	game.begin(1,1927,1)
	var s:=game.s
	var p:=Vector2i(3,3)
	s.pos=Vector2(3,4)
	s.blocks[p]=["coop"]
	s.craft.hens[p]={"name":"Wren","fed":false,"eggs":0}
	var prior:Mesh
	for n:int in [0,1,2,3,4,5,6,7,8,9,10,72]:
		s.craft.hens[p].eggs=n
		var coop:=Block.make(s,p)
		var mesh:Mesh=coop.get_node("Coop").get_child(0).mesh
		verify((mesh!=prior)==(n<=10),"nest or overflow changes at "+str(n))
		verify(mesh.get_aabb().size.x<1.2 and mesh.get_aabb().size.z<1.2,"basket stays inside cell")
		verify(s.craft.hens[p].eggs==n,"drawing cannot change nest")
		prior=mesh
		coop.free()
	var count:=s.count("egg")
	Homes.henhouse(s,p,"eggs")
	Homes.henhouse(s,p,"eggs")
	verify(s.count("egg")==count+72 and s.craft.hens[p].eggs==0,"whole stock collected once")

