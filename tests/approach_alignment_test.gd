extends SceneTree
## Compare the assembled 3D thresholds with the paved route, independently
## of any camera heading or entrance metadata. No campaign data on disk.
const Session = preload("res://core/session.gd")
const Props = preload("res://pilgrimage3d/dungeon.gd")
const Floor = preload("res://pilgrimage3d/terrain.gd")
const Body = preload("res://combat/space.gd")
const SEEDS := [1927,-154,0,660,7744,3301,4050,-2147483647,2147483647]
var checks := 0
var failures := 0
var entrances := 0
var passages := 0

func check(ok:bool, what:String) -> void:
	checks+=1
	if ok: return
	failures+=1
	if failures<=12: printerr("FAIL ",what)

func _initialize() -> void:
	var game := Session.new()
	for layout:int in range(1,6):
		for number:int in SEEDS:
			game.begin(1,number,0)
			var s := game.s
			s.flags.world_generation = layout
			if layout<5: s.flags.erase("southbank")
			s.unlocked=6
			s.day=15
			game.world.configure(s)
			for a:Dictionary in game.world.anchors:
				if a.kind not in Props.OUTSIDE: continue
				var p:Vector2i = a.p
				var junction := Vector2i(p.x,game.world.atlas._road_y[p.x])
				var d := (junction-p).sign()
				var label := "%s v%d seed %d" % [a.id,layout,number]
				check(d!=Vector2i.ZERO and game.world.tile(p).solid,"sill "+label)
				for step:int in range(1,absi(junction.y-p.y)+1):
					var cell := p+d*step
					var tile := game.world.tile(cell)
					check(tile.ground=="road" and tile.protected and tile.region<=a.region and Body.fits(s,Vector2(cell)),"route "+label+" "+str(cell))
				check(a.get("approach")==d,"last paved segment "+label)
				entrances+=1
				if number==1927 or (layout==5 and a.kind=="dungeon"):
					_mesh(game,a,d,label)
	_walk()
	print("Approaches ",entrances," sites, ",passages," enter/leave trips, ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func _mesh(game:Session,a:Dictionary,d:Vector2i,label:String) -> void:
	var node := Props.make(a,game.s)
	var mouth := node.get_child(0) as Node3D
	var pose := node.transform*mouth.transform
	var front := Vector3(d.x,0,d.y)
	check(pose.basis.z.is_equal_approx(front),"opening "+label+" points "+str(pose.basis.z)+" expected "+str(front))
	if a.kind=="dungeon":
		var arrow := mouth.get_node("Approach") as MeshInstance3D
		var bounds := pose*arrow.transform*arrow.get_aabb()
		var center := bounds.get_center()
		var side := front.cross(Vector3.UP)
		check(absf(center.dot(side))<.001 and center.dot(front)>.5,"threshold "+label)
		# Stream each cell alone so a chunk boundary can split the stairs
		# and rails from the tile carrying the mesh.
		for step:int in range(3 if a.id=="dungeon0" else 2):
			var p:Vector2i = a.p+step*d
			var ground := Floor.build(game.world,game.s,Rect2i(p,Vector2i.ONE)) as MeshInstance3D
			var data := ground.mesh.surface_get_arrays(0)
			var cells:PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
			check(cells.size()==4 and cells[0].x==Floor.Kind.LANE,"unobstructed paving "+label)
			ground.free()
		if game.s.seed_value==1927 and game.world.atlas.generation==5:
			var frame := mouth.get_child(0) as MeshInstance3D
			var shell:PackedVector3Array = frame.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var marks:PackedVector3Array = arrow.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for i in range(0,marks.size(),3):
				var p := (marks[i]+marks[i+1]+marks[i+2])/3.
				check(_supported(shell,p),"arrow on tread "+label)
			if a.id=="dungeon0": _rails(shell,pose)
	node.free()

func _supported(shell:PackedVector3Array,p:Vector3) -> bool:
	for i in range(0,shell.size(),3):
		if absf(shell[i].y-p.y)>.01: continue
		var hit:Variant = Geometry3D.ray_intersects_triangle(p,Vector3.DOWN,shell[i],shell[i+1],shell[i+2])
		if hit!=null and p.distance_to(hit)<.008: return true
	return false

func _rails(shell:PackedVector3Array,pose:Transform3D) -> void:
	# Both edges of each rail should stay the same distance from the road
	# centre, with no vertical jump where neighbouring lengths join.
	var gauge:float = preload("res://pilgrimage3d/dungeon_dressing.gd").HALF_GAUGE
	var joints := {}
	for local:Vector3 in shell:
		var point := pose*local
		if point.y<.11 or point.y>.14 or absf(point.x)>.42: continue
		var offset := absf(point.x)-gauge
		if not is_equal_approx(absf(offset),.039): continue
		var key := roundi(point.z*1000)
		if not joints.has(key): joints[key]={}
		var bank:Dictionary = joints[key]
		var edge := roundi(point.x*1000)
		check(is_equal_approx(bank.get(edge,point.y),point.y),"level rail joint")
		bank[edge]=point.y
	check(joints.size()==14 and joints.has(-1610) and joints.has(2160),"tracks reach from tunnel to road")
	for bank:Dictionary in joints.values():
		check(bank.size()==4,"parallel rails straddling the road centre")

func _walk() -> void:
	for index:int in 13:
		var game := Session.new()
		game.begin(1,1927,0)
		var id := "dungeon%d"%index
		var a := game.world.lookup(id)
		var s := game.s
		s.unlocked=a.region
		s.story.arrivals[a.region]=true
		s.flags.faction="free"
		var start := Vector2(a.p.x,game.world.atlas._road_y[a.p.x])
		game.move_to("field","",a.region,1,start)
		var forward := start.direction_to(Vector2(a.p))
		for step:int in 480:
			if s.pos.distance_to(Vector2(a.p))<=1.03: break
			game.step(1.0/60.0,{"move":forward})
		var outside := s.pos
		check(outside.distance_to(Vector2(a.p))<=1.03 and a in game.candidates(),"arrival "+id)
		var action := game.interact(a)
		if index>=7:
			check(action=="go:beyond:site:"+id and game.beyond.act(s,"enter:"+id)=="do:enter:"+id,"optional descent "+id)
			game.enter(id)
		check(s.mode=="dungeon" and s.place==id and s.floor_no==1,"enter "+id)
		game.leave()
		check(s.mode=="field" and s.pos.is_equal_approx(outside) and Body.fits(s,s.pos),"return "+id)
		passages+=1
