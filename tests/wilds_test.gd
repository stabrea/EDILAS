extends SceneTree
## The eastern story anchors and three legacy layouts must never move.
const Session := preload("res://core/session.gd")
const Land := preload("res://world/terrain.gd")
const Frontier := preload("res://world/frontier.gd")
const Wilds := preload("res://journey/wilds.gd")
const Floor := preload("res://pilgrimage3d/terrain.gd")
const Shark := preload("res://pilgrimage3d/wilds.gd")
const Body := preload("res://combat/space.gd")
const Swim := preload("res://journey/swimming.gd")
const Archive := preload("res://core/archive.gd")
var checks := 0
var errors := 0

func ok(valid: bool,label: String) -> void:
	checks+=1
	if not valid:
		errors+=1
		if errors<8: printerr("FAIL narrows ",label)

func _initialize() -> void:
	go.call_deferred()

func survey() -> void:
	var locations := {}
	for i: int in 40:
		var n: int = [0,1,1927,-1,2147483647,-2147483647][i] if i<6 else i*9079
		var old := Land.new(n,true,true)
		var land := Land.new(n,true,true,true)
		ok(old.generation==3 and land.generation==4,"explicit version")
		ok(old.anchors==land.anchors,"all authored anchors retained")
		var ford := Frontier.crossing(n)
		var pool := Frontier.reef(n)
		locations[pool]=true
		# The original path has two right-angle bends. The bank walk then
		# runs parallel to the river and passes both ivy patches.
		var p := Vector2i(-11,-2)
		for q: Vector2i in [Vector2i(-33,-2),Vector2i(-33,ford.y),ford,ford+Vector2i(5,0),pool+Vector2i(5,0)]:
			while p!=q:
				p+=(q-p).sign()
				var tile := land.terrain(p)
				# The two unpaved cells at the very edge of Haven stay as authored.
				var linked: bool = tile==old.terrain(p) if p.x>=-13 else (tile.protected and tile.ground=="road")
				ok(not tile.solid and linked and tile.region<=1 and not tile.has("ivy"),"reachable "+str([n,p]))
		ok(land.terrain(ford).get("bridge",false),"continuous crossing")
		ok(land.terrain(pool).get("depth",0)==3,"deep pool")
		ok(land.terrain(pool+Vector2i(3,2)).object=="fish" and land.terrain(pool+Vector2i(3,-2)).object=="fish","fishing banks")
		ok(land.terrain(pool+Vector2i(4,signi(pool.y-ford.y))).get("ivy",false),"visible ivy")
		for p2: Vector2i in [Vector2i(-21,-2),Vector2i(4,6),Vector2i(0,0),Vector2i(80,1),Vector2i(-60,123)]:
			ok(old.terrain(p2)==land.terrain(p2),"stable old route")
		for j: int in range(-8,9):
			var x := pool+Vector2i(j,0)
			var cell := land.terrain(x)
			ok(cell.region==old.terrain(x).region and land.tile(x)==cell,"region and tile agreement")
		for j: int in range(-15,15):
			var water := true
			for dx: int in [-1,0,1]:
				var site := Vector2i(pool.x+dx,j)
				water = water and land.terrain(site).get("depth",0)>0
			if j==ford.y:
				ok(not water,"causeway above river")
			else:
				ok(land.terrain(Vector2i(pool.x,j)).get("depth",0)>0,"continuous channel")
	ok(locations.size()>=20,"route diversity")
	print("40 seeds, ",locations.size()," ford variants")

func interconnected() -> void:
	# Preserve every trail across the shifted north and south road approaches.
	for seed_value: int in [42,-73,1927,19022731]:
		var land := Land.new(seed_value,true,true,true)
		var queue: Array[Vector2i] = [Frontier.ENTRY]
		var seen := {Frontier.ENTRY:true}
		var sites := {}
		var area := Rect2i(Frontier.OFFSET+Vector2i(-5,-2)*32,Vector2i(5,5)*32)
		var i := 0
		while i<queue.size():
			var p := queue[i]
			var cell := land.tile(p)
			if cell.has("landmark_id"): sites[cell.landmark_id] = true
			i+=1
			for step: Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
				var q := p+step
				if seen.has(q) or not area.has_point(q): continue
				var other := land.tile(q)
				if other.ground=="road" and not other.solid:
					seen[q] = true
					queue.append(q)
		ok(sites.size()==26 and sites.has("wild:moonwash"),"all 25 district centers and new crossing reachable")

func play(game: Session) -> void:
	var s := game.s
	ok(game.world.atlas.generation==5,"new game opts into version 5")
	var p := Frontier.reef(s.seed_value)
	s.pos=Vector2(p)
	ok(not Body.fits(s,s.pos,true) and not Swim.active(s),"cannot swim through a locked region")
	s.unlocked=1
	ok(Body.fits(s,s.pos,true) and Swim.active(s),"swim after unlocking Rotwood")
	var peak := p+Vector2i(-6,0)
	ok(game.world.tile(peak).get("ridge",0)==4 and not Body.fits(s,Vector2(peak),true),"impassable peak")
	var ivy := p+Vector2i(4,1)
	s.pos=Vector2(ivy)
	ok(Wilds.hazard(s)=="ivy" and Wilds.status(s).contains("ivy"),"avoidable ivy")
	for i in 3: Wilds.tick(s,0.1)
	s.pos.x+=1
	Wilds.tick(s,0.1)
	ok(s.hp==100.0 and not s.has_meta(Wilds.CONTACT),"stepping off avoids damage")
	s.pos.x-=1
	for i in 80: Wilds.tick(s,0.1)
	ok(s.hp==97.0,"one brush per contact")
	s.pos=Vector2(p)
	Wilds.tick(s,0.1)
	s.pos=Wilds.location(s)+Wilds.heading(s)*0.54
	ok(Wilds.hazard(s)=="shark" and Wilds.status(s).contains("shark"),"snout warning")
	for i in 9: Wilds.tick(s,0.1)
	ok(s.hp==91.0,"bite setback")
	s.pos=Vector2(Frontier.crossing(s.seed_value))
	Wilds.tick(s,0.1)
	ok(not Swim.active(s) and Wilds.status(s).contains("planks"),"cross dry")
	game._chart()
	ok(s.visited.has("wild:moonwash"),"crossing logged by actual exploration")
	s.region=1
	var db := Archive.new("test_river",true)
	var fields := {}
	for field: String in db._types: fields[field]=s.get(field)
	ok(db._valid(bytes_to_var(var_to_bytes(fields)),s.slot),"discovery and injuries are valid archive data")
	s.hp=2.0
	s.pos=Vector2(ivy)
	for i in 9: Wilds.tick(s,0.1)
	ok(s.hp==1.0,"nonlethal")
	Wilds.tick(s,0.0)
	s.pos=Vector2(p)
	Wilds.tick(s,0.1)
	s.difficulty=0
	s.pos=Vector2(ivy)
	for i in 9: Wilds.tick(s,0.1)
	ok(s.hp==1.0 and s.stamina<100.0,"story stamina only")

func geometry(game: Session) -> void:
	var s := game.s
	var pool := Frontier.reef(s.seed_value)
	s.pos=Vector2(pool)
	var ground := Floor.build(game.world,s,Rect2i(pool-Vector2i(9,11),Vector2i(16,22))) as MeshInstance3D
	ok(ground.get_aabb().end.y>2.6 and ground.mesh.get_surface_count()==1,"relief batched")
	ground.free()
	var fish := Shark.new()
	root.add_child(fish)
	var times: Array[int] = []
	for i in 260:
		s.elapsed=i*0.05
		var head := Wilds.location(s)+Wilds.heading(s)*0.98
		var tail := Wilds.location(s)-Wilds.heading(s)*1.55
		for tip: Vector2 in [head,tail]:
			ok(game.world.tile(Vector2i(tip.round())).get("depth",0)>=2,"shark stays off bank")
		var stamp := Time.get_ticks_usec()
		fish.sync(s,i>=215)
		if i>=20: times.append(Time.get_ticks_usec()-stamp)
		ok(fish.visible and fish.mesh.get_surface_count()==1 and fish.get_aabb().is_finite(),"single animated predator batch")
	times.sort()
	print("Shark CPU microseconds median ", times[119]," p95 ",times[227])
	for legacy: int in [1,2,3]:
		s.flags.world_generation=legacy
		game.world.configure(s)
		fish.sync(s,false)
		ok(not fish.visible and Wilds.hazard(s)=="" and not game.world.tile(pool).has("depth"),"legacy world untouched")
	fish.free()

func go() -> void:
	var game := Session.new()
	game.begin(1,1927,1)
	survey()
	interconnected()
	play(game)
	geometry(game)
	print("Narrows ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)
