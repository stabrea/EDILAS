extends SceneTree
## Check the generated routes and the actual landing and track meshes.
const Axis = preload("res://world/dungeon_axis.gd")
const Props = preload("res://pilgrimage3d/dungeon.gd")
const State = preload("res://core/state.gd")
const World = preload("res://world/world.gd")
const Session = preload("res://core/session.gd")
const OUTBOUND := [Vector2i.RIGHT,Vector2i.UP,Vector2i.UP,Vector2i.RIGHT,Vector2i.UP]
const INBOUND := [Vector2i.LEFT,Vector2i.LEFT,Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN]
var checks := 0
var failures := 0
var floors := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 10: printerr("FAIL ",label)

func _initialize() -> void:
	var s := State.new()
	var world := World.new()
	s.difficulty = 0
	s.flags = {"mine_ruleset":1,"ritual":true}
	check(Axis.spawn_direction(null)==Vector2i.ZERO,"no interior")
	s.mode = "room"
	s.place = "home"
	world.configure(s)
	check(Axis.spawn_direction(world.interior)==Vector2i.ZERO,"ordinary rooms keep their own bearing")
	s.mode = "shadow_field"
	s.place = "shadow_world"
	world.configure(s)
	var gate := Props.make(world.lookup("shadow_exit"),s)
	check(gate.basis.z == Vector3.BACK and world.spawn()==Vector2(0,2),"shadow return faces the arrival road")
	gate.free()
	_walk()
	for number: int in [1927,-154,7744]:
		s.seed_value = number
		s.mode = "field"
		world.configure(s)
		s.mode = "dungeon"
		for site: Dictionary in world.atlas.anchors:
			if site.kind not in ["dungeon","rift","shadow"]: continue
			s.region = site.region
			s.place = site.id
			for floor_no in range(1,world.floors(s.place)+1):
				s.floor_no = floor_no
				_floor(world,s)
		s.place = "strata"
		for floor_no in range(6,121):
			s.region = World.strata_region(floor_no)
			s.floor_no = floor_no
			_floor(world,s)
	print("Interior alignment ",floors," floors, ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func _walk() -> void:
	var game := Session.new()
	game.begin(1,1927,0)
	for i in 5:
		game.move_to("dungeon","dungeon0",0,i+1)
		var origin := game.s.pos
		var heading := game.s.facing
		check(heading==Vector2(OUTBOUND[i]),"spawn faces freight line on floor %d"%(i+1))
		var reached := false
		for tick in 150:
			game.step(1./60.,{"move":heading})
			if game.world.tile(Vector2i(game.s.pos.round())).ground=="road":
				reached = true
				break
		check(reached and (game.s.pos-origin).normalized().is_equal_approx(heading),"walk from entry to first corridor")
	game.s.facing = Vector2.LEFT
	var arrival := game.s.pos
	game.restore(game.s)
	check(game.s.pos==arrival and game.s.facing==Vector2.LEFT,"restoring keeps the player's heading and position")

func _floor(world: World,s: State) -> void:
	world.configure(s)
	floors += 1
	var label := "%s/%d seed %d "%[s.place,s.floor_no,s.seed_value]
	var rooms := world.interior
	var start := Vector2i(rooms.start)
	var outbound := Axis.spawn_direction(rooms)
	var inbound := Axis.approach(world.lookup("stairs"),rooms)
	_corridor(world,start,outbound,label+"departure")
	_corridor(world,world.lookup("stairs").p,inbound,label+"stairs")
	if s.place=="dungeon0":
		check(outbound==OUTBOUND[s.floor_no-1] and inbound==INBOUND[s.floor_no-1],label+"survey")
		var before := hash([rooms.cells,rooms.anchors,rooms.hostiles])
		_rails(world,s,label)
		check(before==hash([rooms.cells,rooms.anchors,rooms.hostiles]),label+"stable layout")
	if s.place=="dungeon0" or s.seed_value==1927:
		for id: String in ["stairs","exit"]:
			var a := world.lookup(id)
			var face := inbound if id=="stairs" else outbound if start==a.p else Vector2i.UP
			var node := Props.make(a,s,rooms)
			check(node.basis.z.is_equal_approx(Vector3(face.x,0,face.y)),label+id+" front")
			if id=="exit":
				_chevrons(node.get_node("Daylight"),label)
			node.free()

func _corridor(world: World,p: Vector2i,d: Vector2i,label: String) -> void:
	check(d.length_squared()==1,label+" cardinal")
	for step in range(1,7):
		var tile := world.tile(p+d*step)
		if tile.solid: break
		if tile.ground=="road":
			check(true,label)
			return
	check(false,label+" leads into a wall or obstruction")

func _chevrons(part: MeshInstance3D,label: String) -> void:
	var tips := 0.
	var ends := 0.
	var n := 0
	var m := 0
	for v: Vector3 in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if absf(v.x)<0.05:
			tips += v.z
			n += 1
		elif absf(v.x)>0.25:
			ends += v.z
			m += 1
	check(n>0 and m>0 and tips/n < ends/m-0.1,label+"arrows point into the exit")

func _rails(world: World,s: State,label: String) -> void:
	var art := Props.dressing(world,s)
	var works := art.get_node("PitWorks") as MeshInstance3D
	var rail_tops := {}
	var stairs: Vector2i = world.lookup("stairs").p
	var exit: Vector2i = world.lookup("exit").p
	var clear := true
	var tips := {}
	for v: Vector3 in works.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var tile := Vector2i(Vector2(v.x,v.z).round())
		if is_equal_approx(v.y,0.09):
			rail_tops[tile] = true
			for landing: Vector2i in [stairs,exit]:
				var gap := (Vector2(v.x,v.z)-Vector2(landing)).abs()
				if is_equal_approx(maxf(gap.x,gap.y),0.604): tips[landing] = true
		if tile==stairs or tile==exit: clear = false
	check(clear and tips.size()==2,label+"rails meet both landings without crossing the treads")
	check(rail_tops.has(Vector2i(-11,9)),label+"retreat rail")
	for route: Array in Axis.Rooms.FLOOR_STYLES[s.floor_no-1]:
		for j in range(1,route.size()):
			var p := world.interior._center(route[j-1])
			var end := world.interior._center(route[j])
			var d := (end-p).sign()
			p += d
			while p != end:
				check(rail_tops.has(p) and not world.tile(p).solid,label+"track "+str(p))
				p += d
	if s.floor_no==2:
		var valve := Props.make(world.lookup("mine_valve_1"),s,world.interior)
		var pipe := valve.get_node("Pipe") as MeshInstance3D
		var bounds := valve.transform * pipe.transform * pipe.get_aabb()
		check(bounds.end.x < -0.4,label+"middle drain clears the rails")
		valve.free()
	if s.floor_no==3:
		var lamps := art.get_node("Gaslamps") as MeshInstance3D
		var junction := Vector2(-11,0)
		var marked := false
		for v: Vector3 in lamps.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if Vector2(v.x,v.z).distance_to(junction+Vector2.RIGHT*1.36)<0.2:
				marked = true
		check(marked,label+"return loop marked from the freight junction")
	art.free()
