extends SceneTree

const Session = preload("res://core/session.gd")
const Terrain = preload("res://world/terrain.gd")
const Frontier = preload("res://world/frontier.gd")
const Archive = preload("res://core/archive.gd")
const Nodes = preload("res://journey/nodes.gd")
const DIR := [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]

var checks := 0
var failures := 0

func check(valid: bool, title: String) -> void:
	checks += 1
	if not valid:
		failures += 1
		if failures < 12:
			printerr("FAIL Frontier ",title)

func _initialize() -> void:
	quit(1)
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		return
	_seeds()
	_network()
	_saves()
	_profile()
	print("FRONTIER ",checks," checks; failures ",failures)
	quit(1 if failures else 0)

func _seeds() -> void:
	var kinds := {}
	var patterns := {}
	var p := Frontier.ENTRY
	for i: int in 32:
		var seed_value: int = [0,-1,1927,2147483647][i] if i<4 else i*53713-745
		var land := Terrain.new(seed_value,true)
		var old := Terrain.new(seed_value,false)
		var near := land.tile(p)
		check(near.has("landmark") and near.region==0 and not near.solid, "safe first discovery")
		for x: int in range(-21,-10):
			var step := land.tile(Vector2i(x,-2))
			check(not step.solid and step.region==0,"entry path")
		for x: int in range(234,248):
			check(not land.tile(Vector2i(x,0)).solid,"east link")
		kinds[land.tile(p+Vector2i(-1,1)).object] = true
		check(land.tile(p+Vector2i(1,-1)).object in ["herb","bush","mushroom"],"nearby forage")
		if i < 3:
			for y: int in range(-16,16):
				for x: int in range(-13,235):
					var point := Vector2i(x,y)
					check(old.terrain(point)==land.terrain(point),"authored terrain")
			for group: Dictionary in [land._safe,land._props,land._landscape,land._water,land._clearing]:
				for point: Vector2i in group:
					check(old.terrain(point)==land.terrain(point),"protected stamp")
		var sample: Array = []
		for point: Vector2i in [Vector2i(-300,-360),Vector2i(2500,802),Vector2i(-75042,-9151),Vector2i(105030,-207771)]:
			check(land.tile(point)==land.terrain(point),"chunk and direct match")
			check(land.tile(point).region==6,"no shortcut into an earlier region")
			sample.append(land.tile(point))
		patterns[hash(sample)] = true
	check(kinds.size()==6,"all site types across 32 seeds: "+str(kinds))
	check(patterns.size()>18,"distinct distant terrain samples")
	print("SURVEY distinct signatures ",patterns.size(),"/32, harvest types ",kinds.keys())

func _network() -> void:
	# Flood only the generated trail. This must cross both signs of the y axis
	# and negative x chunk seams using no pass through water or natural props.
	for seed_value: int in [42,-73,1927,19022731]:
		var land := Terrain.new(seed_value)
		var queue: Array[Vector2i] = [Frontier.ENTRY]
		var seen := {Frontier.ENTRY:true}
		var found := {}
		var bounds := Rect2i(Frontier.OFFSET+Vector2i(-5,-2)*32,Vector2i(5,5)*32)
		var idx := 0
		while idx < queue.size():
			var pos := queue[idx]
			var tile := land.tile(pos)
			if tile.has("landmark_id"):
				found[tile.landmark_id] = true
			idx += 1
			for direction: Vector2i in DIR:
				var next := pos+direction
				if seen.has(next) or not bounds.has_point(next):
					continue
				var near := land.tile(next)
				if near.ground=="road" and not near.solid:
					seen[next]=true
					queue.append(next)
		check(found.size()==25,"disconnected district in seed %d: %d/25" % [seed_value,found.size()])

func _saves() -> void:
	var game := Session.new()
	game.begin(1,1927,1)
	var db := Archive.new("frontier_"+str(OS.get_process_id()),true)
	var p := Frontier.ENTRY
	var spot := p+Vector2i(1,-1)
	var site := game.world.tile(p)
	check(not game.s.visited.has(site.landmark_id),"fetch never grants discovery")
	game.s.pos = Vector2(p)
	var xp: int = game.s.xp
	game._chart()
	check(game.s.visited.get(site.landmark_id,false),"visit marks once")
	var notices: int = game.s.messages.size()
	game._chart()
	check(notices==game.s.messages.size() and xp==game.s.xp,"no notice or xp farming")
	var action := {"id":game.world.tile(spot).object,"kind":"resource","p":spot}
	var bag := game.s.bag.duplicate(true)
	game.interact(action)
	check(Nodes.depleted(game.s,spot) and bag!=game.s.bag,"harvest from trail")
	bag = game.s.bag.duplicate(true)
	game.interact(action)
	check(bag==game.s.bag,"depletion prevents double harvest")
	check(db.write(game.s),"write new journey")
	game.begin(2,1927,1)
	game.s.flags.erase("world_generation")
	game.world.configure(game.s)
	check(game.world.atlas.frontier==null and not game.world.tile(p).has("landmark_id"),"same seed legacy record")
	check(db.write(game.s),"write legacy journey")
	var restored := db.read_slot(1)
	check(restored!=null,"read new journey")
	if restored:
		game.restore(restored)
		check(game.world.tile(p)==site and game.s.visited.has(site.landmark_id),"new generation and discovery after load")
		check(Nodes.depleted(game.s,spot) and game.s.bag==bag,"depletion and loot after load")
	var old := db.read_slot(2)
	check(old!=null,"read legacy journey")
	if old:
		game.restore(old)
		check(game.world.atlas.frontier==null and game.world.tile(p)==Terrain.new(1927,false).tile(p),"restored previous layout")
	game.begin(3,1927,1)
	game.s.unlocked=6
	game.s.region=6
	game.s.pos=Vector2(-100000,175000)
	game.s.pos = game.safe_point(game.s.pos)
	game._chart()
	check(db.write(game.s),"distant journey write")
	var far := db.read_slot(3)
	check(far!=null and far.pos==game.s.pos and far.pos.x < -99990,"distant save restores negative coordinate")

func _profile() -> void:
	var land := Terrain.new(7821,true)
	var point := Vector2i(-7850,5024)
	var first := land.tile(point)
	var times: Array[int] = []
	var before := OS.get_static_memory_usage()
	for i: int in range(240):
		var t := Time.get_ticks_usec()
		land.tile(Vector2i(-500-i*16,175))
		times.append(Time.get_ticks_usec()-t)
	times.sort()
	var after := OS.get_static_memory_usage()
	var start := Time.get_ticks_usec()
	for i: int in 100000:
		land.tile(Vector2i(-4320+(i&15),175))
	var warm := Time.get_ticks_usec()-start
	check(land.chunks.size()==100 and land.frontier._districts.size()==Frontier.LIMIT,"bounded terrain and trail plans")
	check(land.tile(point).is_read_only() and land._palette.size() < 128,"shared immutable tile palette")
	check(land.tile(point)==first,"eviction preserves terrain")
	print("FRONTIER cold chunk us p50=",times[120]," p95=",times[228]," peak=",times[-1]," warm 100k us=",warm,
		" memory delta bytes=",after-before," cache count=",land.chunks.size()," district count=",land.frontier._districts.size())
