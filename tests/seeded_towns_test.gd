extends SceneTree
## Travel through protected roads, then reopen five records sharing a seed.
const Session = preload("res://core/session.gd")
const State = preload("res://core/state.gd")
const Archive = preload("res://core/archive.gd")
const Terrain = preload("res://world/terrain.gd")
const World = preload("res://world/world.gd")
const Market = preload("res://community/market.gd")
const Audio = preload("res://audio/director.gd")
const CARDINAL := [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]
var failures := 0
var checks := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 15:
			printerr("FAIL town layout ",what)

func _initialize() -> void:
	quit(1)
	_seeds(3)
	_seeds(5)
	if OS.get_cmdline_user_args().has("--layout-only"):
		print("Seeds only ",checks," checks, ",failures," failures")
		quit(1 if failures else 0)
		return
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		return
	_reopen()
	print("Seeded town checks ",checks,", failures ",failures)
	quit(1 if failures else 0)

# A minimum-region flood catches stranded front steps, protected corridors
# that require the next chapter, and paths broken by solid art or water.
func _reach(land: Terrain) -> Dictionary:
	var todo: Array[Vector2i] = [Vector2i.ZERO]
	var costs := {Vector2i.ZERO:0}
	var cursor := 0
	while cursor<todo.size():
		var p: Vector2i = todo[cursor]
		cursor+=1
		for d: Vector2i in CARDINAL:
			var n := p+d
			if not land._safe.has(n) or int(costs.get(n,7))<=int(costs[p]):
				continue
			var tile := land.terrain(n)
			var cost := maxi(costs[p],tile.region)
			if tile.solid or cost>=int(costs.get(n,7)):
				continue
			costs[n] = cost
			todo.append(n)
	return costs

func _seeds(layout: int) -> void:
	var variants := {}
	var layouts := {}
	var north := {}
	var south := {}
	for i: int in 100:
		var number: int = [0,-1,1927,1,2147483647,-2147483647][i] if i<6 else i*4903-51597
		var land := Terrain.new(number,true,true,layout>=4,layout>=5)
		var v2 := Terrain.new(number,true)
		var costs := _reach(land)
		var towns: Array[Vector2i] = []
		var used := {}
		for x: int in 235:
			check(not land.terrain(Vector2i(x,0)).solid,"main road "+str([number,x]))
		for n: int in land.anchors.size():
			var site: Dictionary = land.anchors[n]
			var old: Dictionary = v2.anchors[n]
			var p: Vector2i = site.p
			var idx: int = site.region
			check(site.id==old.id and site.name==old.name and idx==old.region,"unchanged objective")
			check(land.region_at(p)==idx and not used.has(p),"unique tile in chapter "+str([number,site.id,p]))
			used[p] = true
			if idx==0 or site.kind in ["gate","ruin"] or (site.kind=="dungeon" and site.id=="dungeon%d"%idx):
				check(p==old.p,"stable landmark "+str([number,site.id]))
			elif site.kind=="town":
				towns.append(p)
				var id := int(str(site.id).trim_prefix("town"))
				check(p==Terrain.town_position(number,id,layout),"town reproduction")
				check(int(costs.get(p+Vector2i(0,2),7))==idx,"door reach "+str([number,site.id,p]))
				for d: Vector2i in CARDINAL:
					check(not land.terrain(p+d*2).solid,"clear approach "+str([number,site.id,p,d]))
				if p.y<0: north[id] = true
				else: south[id] = true
			else:
				var near := false
				for d: Vector2i in CARDINAL:
					if int(costs.get(p+d,7))<=idx: near = true
				check(near,"branch access "+str([number,site.id,p]))
			if idx>0 and site.kind in ["town","rift","shadow","dungeon"]:
				if site.kind=="dungeon" and site.id=="dungeon%d"%idx: continue
				if not variants.has(site.id): variants[site.id] = {}
				variants[site.id][p] = true
		check(towns.size()==11,"same town count")
		layouts[hash(towns)] = true
	check(layouts.size()==100,"distinct town layouts in seed sample")
	check(north.size()==11 and south.size()==11,"both banks across seeds")
	check(variants.size()==18,"11 towns, 5 additional side caves and 2 breaches")
	var low := 100
	for key: String in variants:
		var total: int = variants[key].size()
		if key.begins_with("town"): low = mini(low,total)
		check(total>10,"variation for "+key)
	print("Geography v",layout," ",layouts.size(),"/100 distinct layouts. Minimum town variants ",low)

func _reopen() -> void:
	var game := Session.new()
	var archive := Archive.new("seeded_towns_%s_%s"%[OS.get_process_id(),Time.get_ticks_usec()],true)
	var music := Audio.new()
	var sites := {}
	for layout: int in [1,2,3,4,5]:
		game.begin(layout,1927,1)
		check(game.s.flags.get("world_generation")==5,"new journey uses distinct districts and wilds")
		if layout==1: game.s.flags.erase("world_generation")
		else: game.s.flags.world_generation = layout
		game.world.configure(game.s)
		var s := game.s
		var positions: Array[Vector2i] = []
		for n: int in range(1,12):
			var id := "town%d"%n
			var site := game.world.lookup(id)
			var region: int = site.region
			var p: Vector2i = site.p
			if layout<3:
				var legacy := Vector2i(34*region+2,-4) if n<=6 else Vector2i(34*region+8,14)
				check(p==legacy,"legacy town position "+id)
			positions.append(p)
			s.visited[id] = true
			s.unlocked = region-1
			var before := s.pos
			game.warp(id)
			check(s.pos==before,"gate prevents travel")
			s.unlocked = region
			game.warp(id)
			check(s.pos==Vector2(p)+Vector2(0,2) and s.near(id) and Market.city(s)==n,"travel and market "+id)
			if layout>=3:
				music.update(s)
				check(music.score.theme=="town","town score "+id)
		sites[layout]=positions
		check(archive.write(s),"write "+str(layout)+" "+archive.error)
	music.free()
	check(sites[1]==sites[2] and sites[2]!=sites[3],"legacy agreement and new layout")
	check(sites[3]==sites[4] and sites[4]!=sites[5],"river records retain their towns")
	for layout: int in [2,3,1,3,5,4,5]:
		var saved := archive.read_slot(layout)
		check(saved!=null,"read generation "+str(layout))
		if saved==null: continue
		game.restore(saved)
		check(game.world.atlas.generation==layout and (game.world.atlas.frontier!=null)==(layout>=2),"same seed version isolation")
		for n: int in range(1,12):
			check(game.world.lookup("town%d"%n).p==sites[layout][n-1],"restore exact site")
		check(saved.near("town11"),"still next to market")
