extends RefCounted
## The active journey is independent of the view. Only this owner changes modes.
const State = preload("res://core/state.gd")
const World = preload("res://world/world.gd")
const MineSupplies = preload("res://world/mine_supplies.gd")
const Puzzles = preload("res://world/puzzles.gd")
const Story = preload("res://story/story.gd")
const Craft = preload("res://craft/craft.gd")
const Gear = preload("res://craft/gear.gd")
const Community = preload("res://community/social.gd")
const Combat = preload("res://combat/combat.gd")
const Arena = preload("res://arena/arena.gd")
const Mark = preload("res://mark/mark.gd")
const Ecology = preload("res://journey/ecology.gd")
const Beyond = preload("res://beyond/beyond.gd")
const Body = preload("res://combat/space.gd")
const Kitchen = preload("res://kitchen/kitchen.gd")
const Nutrition = preload("res://journey/nutrition.gd")
const Mines = preload("res://depths/mines.gd")
const Covenant = preload("res://story/covenant.gd")
const Crossings = preload("res://world/crossings.gd")
const Clinic = preload("res://community/clinic.gd")
const Bath = preload("res://journey/bath.gd")
const Watch = preload("res://journey/contact.gd")
const Party = preload("res://community/party.gd")
const Orchard = preload("res://journey/orchard.gd")
const Wilds = preload("res://journey/wilds.gd")
const Paddock = preload("res://community/stable.gd")
const REGIONS := ["Haven", "Rotwood", "Ashlands", "Drowned Depths", "Bone Wastes", "Void", "EDILAS"]
const ITEMS := {"tree":"Cut timber", "ore":"Mine outcrop", "bush":"Pick berries", "fish":"Cast a line", "herb":"Gather herbs", "mushroom":"Pick mushrooms"}
const SAFETY := 2.4
signal checkpoint
signal berries_picked(point: Vector2i)

var s: State
var world := World.new()
var story := Story.new()
var craft := Craft.new()
var social := Community.new()
var combat := Combat.new()
var arena := Arena.new()
var mark := Mark.new()
var eco := Ecology.new()
var puzzle := Puzzles.new()
var beyond := Beyond.new()
var mines := Mines.new()
var kitchen := Kitchen.new()
var household := preload("res://community/household.gd").new()
var party := Party.new()
var stable := Paddock.new()
var pantry := preload("res://craft/pantry.gd").new()
var water := preload("res://journey/waterworks.gd").new()
var covenant := Covenant.new()
var modules: Dictionary = {"kitchen":kitchen, "mines":mines, "story":story, "craft":craft, "social":social, "combat":combat, "mark":mark, "eco":eco, "puzzle":puzzle, "beyond":beyond}
var _tile_at := Vector2i.MAX
var _encounters: Array[Vector2i] = []
var _seen_cell := Vector2i.MAX

func _init() -> void:
	modules.merge({"water":water,"stable":stable,"family":household,"pantry":pantry,"covenant":covenant})
	modules["school"] = preload("res://community/school.gd").new()
	modules["science"] = preload("res://community/science.gd").new()
	modules["expedition"] = Crossings.new()
	modules["bath"] = Bath.new()
	modules["clinic"] = Clinic.new()
	modules["party"] = party
	modules["posts"] = preload("res://community/relay_board.gd").new()

func begin(slot: int, world_seed: int, difficulty: int, previous: State = null) -> void:
	s = State.new()
	# New journeys opt in; pre-variant saves keep their original shrine rules.
	s.flags["mine_ruleset"] = 1
	s.flags["world_generation"] = World.Terrain.DISTRICTS
	s.seed_value = world_seed
	s.slot = slot
	s.difficulty = difficulty
	if previous:
		s.cycle = previous.cycle + 1
		s.flags["prior_ending"] = previous.ending
	_bind()
	world.configure(s)
	s.pos = world.spawn()
	eco.bind(world)
	craft.start(s)
	kitchen.start(s)
	combat.start(s)
	Gear.migrate(s)
	story.start(s)
	social.start(s)
	mark.start(s)
	if previous:
		s.mark = previous.mark.duplicate(true)
		s.level = previous.level
		s.xp = previous.xp
		mark.new_cycle(s)
	eco.start(s)
	beyond.start(s)
	mines.start(s)
	s.flags["ready"] = true
	combat.enter(s)
	_chart()
	_reset_cache()

func restore(saved: State) -> void:
	s = saved
	Gear.migrate(s)
	kitchen.start(s)
	mines.start(s)
	_bind()
	world.configure(s)
	if s.mode == "shadow_field" and not Body.fits(s,s.pos):
		s.pos = safe_point(s.pos)
	eco.bind(world)
	_reset_cache()

func _bind() -> void:
	s.trade_fn = craft.trade
	s.award_fn = mark.award
	s.block_fn = blocked
	s.tile_fn = world.tile
	s.near_fn = near
	s.mod_fn = bonus

func bonus(state: State, key: String) -> float:
	var food := Nutrition.stamina_bonus(state) if key=="stamina" else 0.0
	return food + mark.bonus(state, key) + craft.bonus(state, key) + social.bonus(state, key) + beyond.bonus(state, key) + mines.bonus(state, key) + Covenant.bonus(state,key) + Clinic.bonus(state,key)

func _reset_cache() -> void:
	_tile_at = Vector2i.MAX
	_seen_cell = Vector2i.MAX
	_encounters.clear()

func blocked(p: Vector2i) -> bool:
	var tile: Dictionary = world.tile(p)
	if s.mode == "field":
		if int(tile.region) > s.unlocked:
			return true
		if s.blocks.has(p):
			if craft.solid(s, p):
				return true
			if "bridge" in s.blocks[p]:
				return false
	if tile.solid and tile.object in ["tree", "ore", "bush"] and eco.depleted(s, p):
		return false
	return tile.solid

func near(id: String) -> bool:
	for a: Dictionary in world.anchors:
		if a.kind == "npc" and (a.id == s.companion or a.id == Party.second_id(s)):
			continue
		if (a.id == id or a.kind == id) and s.pos.distance_to(Vector2(a.p)) <= SAFETY:
			return true
	if s.mode == "field":
		var center := Vector2i(s.pos.round())
		for x: int in range(-2, 3):
			for y: int in range(-2, 3):
				var p := center + Vector2i(x, y)
				if s.blocks.has(p) and id in s.blocks[p] and s.pos.distance_to(Vector2(p)) <= 2.1:
					return true
	return false

func _chart() -> void:
	if s.mode not in ["field", "shadow_field"]:
		return
	var visited: Dictionary = shadow_data().visited if s.mode == "shadow_field" else s.visited
	var p := Vector2i(s.pos.round())
	if s.mode == "field":
		var site := world.tile(p)
		if site.has("landmark_id") and site.landmark_id not in visited:
			visited[site.landmark_id] = true
			s.notify("Discovered  ·  " + str(site.landmark))
			s.sound("quest")
	var coarse := Vector2i(floori(p.x / 4.0), floori(p.y / 4.0))
	if coarse != _seen_cell:
		_seen_cell = coarse
		for x in range(-1, 2):
			for y in range(-1, 2):
				visited[coarse + Vector2i(x,y)] = true
	for a: Dictionary in world.anchors:
		if a.region > s.unlocked or a.id in visited:
			continue
		if s.pos.distance_squared_to(Vector2(a.p)) > 8.5:
			continue
		visited[a.id] = true
		if a.kind in ["town","dungeon","ruin","rift","shadow"]:
			s.award("exploration", 25)
			s.notify("Discovered  ·  " + a.name)
			s.sound("quest")

func step(delta: float, command: Dictionary) -> String:
	if s.mode == "arena":
		var result := arena.tick(s, delta, command)
		if result != "":
			return _resolve_match(result)
		return ""
	s.elapsed += delta
	s.clock += delta
	if s.clock >= 1.0:
		var minutes := floori(s.clock)
		s.clock -= minutes
		advance(minutes)
	var cell := Vector2i(s.pos.round())
	if cell != _tile_at:
		_tile_at = cell
		if s.mode in ["field", "shadow_field"]:
			s.region = world.tile(cell).region
			_chart()
		_encounters = world.combat_spawns(cell)
	combat.tick(s, delta, _encounters, command)
	party.tick(s,delta)
	preload("res://community/refuges.gd").tick(s, delta)
	craft.tick(s, delta)
	Nutrition.tick(s, delta)
	eco.tick(s, delta)
	Wilds.tick(s,delta)
	Clinic.tick(s,delta)
	Watch.tick(s)
	beyond.tick(s, delta)
	if s.hp <= 0.0 and not mark.rescue(s):
		if Covenant.reclaim(s):
			checkpoint.emit()
			return ""
		return fall()
	return ""

func advance(minutes: int) -> void:
	s.minute += minutes
	while s.minute >= 1440:
		s.minute -= 1440
		s.day += 1
		eco.day(s)
		craft.day(s)
		pantry.day(s)
		social.day(s)
		household.day(s)
		Paddock.day(s)
		mark.day(s)
	world.schedule(s)
	story.whispers(s)

func rest() -> void:
	advance(1440 - s.minute + 420 if s.minute >= 420 else 420 - s.minute)
	eco.rest(s)
	craft.rest(s)
	Nutrition.rest(s)
	beyond.slept(s)
	s.hp = s.max_hp
	s.stamina = s.max_stamina
	s.sound("sleep")
	s.notify("Dawn  ·  Day %d. You woke fully rested." % s.day)
	checkpoint.emit()

func fall() -> String:
	Clinic.fallen(s)
	var cost := mini(50, int(s.gold * [0.0,0.05,0.1][s.difficulty]))
	s.gold -= cost
	s.flags["loss"] = cost
	party.death(s)
	social.death(s)
	eco.rest(s)
	s.hp = s.max_hp
	s.stamina = s.max_stamina
	s.sound("death")
	go_home()
	story.whispers(s)
	return "go:root:fallen"

func move_to(mode: String, id: String, region: int, floor_no: int = 1, at: Vector2 = Vector2.INF) -> void:
	s.mode = mode
	s.place = id
	s.region = region
	s.floor_no = floor_no
	world.configure(s)
	s.pos = world.spawn() if not at.is_finite() else at
	if not Body.fits(s, s.pos, mode == "field"):
		s.pos = safe_point(s.pos)
	s.facing = Vector2(1,0)
	_reset_cache()
	combat.enter(s)
	s.sound("door" if mode == "room" else "travel")

func safe_point(origin: Vector2) -> Vector2:
	for r: int in range(0, 9):
		for dx: int in range(-r,r+1):
			for dy: int in range(-r,r+1):
				var test := origin.round() + Vector2(dx,dy)
				if Body.fits(s,test):
					return test
	return world.spawn()

func shadow_data() -> Dictionary:
	# An optional, versioned branch leaves older saves and the surface untouched.
	var log: Dictionary = s.flags.beyond
	if not log.has("shadow_world"):
		log.shadow_world = {"version":1, "visited":{}, "depleted":{}, "claimed":{}, "return":{}, "shards":0, "studied":false}
	return log.shadow_world

func enter_shadow_world() -> void:
	if s.mode != "field" or s.unlocked < 5 or not s.near("shadow") or s.battle.get("aggro",false):
		s.notify("Reach the Shadow World entrance and clear nearby enemies.")
		return
	var data := shadow_data()
	data["return"] = {"pos":s.pos, "region":s.region}
	move_to("shadow_field", "shadow_world", 5)
	_chart()
	s.notify("The reflected roads cross here. The gate behind you leads home.")
	checkpoint.emit()

func cross(id: String) -> bool:
	if not Crossings.PLACES.has(id) or not Crossings.can_depart(s):
		return false
	s.travel.outside=s.pos
	s.travel.origin=s.region
	advance(20)
	move_to("room",id,0)
	s.visited["crossing_"+id]=true
	checkpoint.emit()
	return true

func land_on_lys() -> bool:
	if not s or s.mode!="room" or s.place!="starport" or s.hp<=0 or not s.near("shuttle"):
		return false
	if Watch.active(s) or s.flags.get("sky_destination",0)!=1:
		return false
	move_to("room","moon_walk",0)
	s.visited["lys_surface"]=true
	checkpoint.emit()
	return true

func back_room() -> bool:
	if s.mode!="room" or s.place!="home" or not (s.near("washdoor") or s.near("bed") or s.near("hearth")):
		return false
	move_to("room","bathhouse",0)
	checkpoint.emit()
	return true

func enter(id: String) -> void:
	var a: Dictionary = world.lookup(id)
	if a.is_empty() or a.region > s.unlocked or s.mode != "field":
		s.notify("That passage is still sealed.")
		return
	s.travel["outside"] = s.pos
	s.travel["origin"] = s.region
	var mode := "room" if a.kind == "room" else "dungeon"
	var floor_no := int(s.travel.get("floor:" + id, 1))
	move_to(mode, id, a.region, floor_no)
	checkpoint.emit()

func descend(n: int) -> void:
	if not mines.allowed(s,n):
		s.notify("Return to the Old Mines lift or repair the next hoist.")
		return
	s.travel["outside"] = s.pos
	s.travel["origin"] = s.region
	move_to("dungeon", "strata", World.strata_region(n), n)
	checkpoint.emit()

func leave() -> void:
	if s.mode=="room" and s.place=="moon_walk":
		move_to("room","starport",0,1,Vector2(4,-1))
		checkpoint.emit()
		return
	if s.mode=="room" and s.place=="bathhouse":
		move_to("room","home",0,1,Vector2(-5,-1))
		checkpoint.emit()
		return
	if s.mode == "shadow_field":
		var frame: Dictionary = shadow_data().get("return", {})
		move_to("field", "", int(frame.get("region",5)), 1, frame.get("pos",Vector2.ZERO))
		checkpoint.emit()
		return
	if s.mode == "field" or s.mode == "arena":
		return
	beyond.retreat(s)
	move_to("field", "", s.travel.get("origin",0), 1, s.travel.get("outside", Vector2.ZERO))
	checkpoint.emit()

func go_home() -> void:
	beyond.retreat(s)
	move_to("field", "", 0)
	checkpoint.emit()

func warp(id: String) -> void:
	var a: Dictionary = world.lookup(id)
	if s.mode != "field" or not s.visited.has(id) or a.is_empty() or a.kind != "town" or a.region > s.unlocked or s.battle.get("aggro", false):
		s.notify("Discover a town and get clear of combat to travel.")
		return
	advance(30)
	move_to("field", "", a.region, 1, Vector2(a.p) + Vector2(0,2))
	_chart()
	checkpoint.emit()

func fight(id: String, rematch: bool = false) -> void:
	preload("res://journey/stance.gd").reset(s)
	if s.mode == "arena":
		return
	s.travel["encounter"] = {"mode":s.mode, "place":s.place, "region":s.region, "pos":s.pos, "floor":s.floor_no, "again":rematch, "boss":id, "hp":s.hp, "energy":s.stamina}
	s.mode = "arena"
	s.place = id
	arena.enter(s, id)
	s.sound("warning")
	checkpoint.emit()

func _resolve_match(result: String) -> String:
	var origin: Dictionary = s.travel.encounter
	var boss: String = origin.boss
	s.arena.clear()
	move_to(origin.mode, origin.place, origin.region, origin.floor, origin.pos)
	if result != "won":
		s.hp = origin.hp
		s.stamina = origin.energy
		s.sound("death")
		return "go:root:retry"
	s.hp = minf(s.max_hp, s.hp + 30.0)
	s.stamina = s.max_stamina
	s.sound("victory")
	var route := ""
	if origin.again:
		var key := "duel:%s:%d" % [boss,s.day]
		if not s.claimed.has(key):
			s.claimed[key] = true
			s.gold += 40
			s.award("combat", 45)
			s.notify("A clean victory.  +40 gold")
		else:
			s.notify("A clean victory. Today's prize is already yours.")
	else:
		route = story.won(s,boss)
		mark.won(s,boss)
	s.travel.erase("encounter")
	checkpoint.emit()
	return route

func optional() -> bool:
	return s.place in ["rift","shadow"] or (s.place.begins_with("dungeon") and int(s.place.trim_prefix("dungeon")) >= 7)

func stairs() -> String:
	if s.difficulty > 0 and not combat.cleared(s):
		s.notify("Defeat a foe on this floor to break the seal.")
		return ""
	if not puzzle.solved(s):
		s.notify("Wake this floor’s shrine before descending.")
		return ""
	if s.place == "strata" and s.floor_no % 5 == 0:
		var outcome := mines.finish(s)
		checkpoint.emit()
		return outcome
	if s.floor_no < world.floors(s.place):
		s.travel["floor:" + s.place] = s.floor_no + 1
		move_to("dungeon", s.place, s.region, s.floor_no + 1)
		checkpoint.emit()
		return ""
	if optional():
		s.travel.erase("floor:" + s.place)
		return beyond.complete(s)
	var action := story.interact(s, "stairs")
	return "do:exit" if action == "" else action

func _cache_key() -> String:
	return "%s:%d:%d" % [s.place, s.floor_no, s.flags.get("rift_tier",1) if s.place == "rift" else 0]
 
func cache_collected() -> bool:
	return s.claimed.has(_cache_key())

func shadow_treasure(id: String) -> void:
	var data := shadow_data()
	if data.claimed.has(id):
		s.notify("The reflection is quiet. You already claimed its cache.")
		return
	if not s.trade({}, {"essence":3, "crystal":2}, 25):
		s.notify("Make room for the whole cache. It will wait here.")
		return
	data.claimed[id] = true
	data.shards = int(data.get("shards",0)) + 1
	s.award("exploration", 35)
	s.sound("loot")
	s.notify("A memory shard, 3 essence, 2 crystal and 25 gold. Take the shards to Eldric.")
	checkpoint.emit()

func treasure() -> void:
	var key := _cache_key()
	if s.claimed.has(key):
		s.notify("The lock hangs open. You took these provisions.")
		return
	var gain := {"crystal":1 + s.region, "herb":2, "poultice":1}
	var additions: Dictionary = MineSupplies.additions(s)
	for item: String in additions:
		gain[item] = additions[item]
	if not s.trade({},gain,15):
		s.notify("No space for the whole cache. Make room and return.")
		return
	s.claimed[key] = true
	s.sound("loot")
	s.notify(("Cache  ·  %d crystal, 2 herbs, a poultice and 15 gold" % (s.region+1)) + MineSupplies.note(s))

func interact(a: Dictionary) -> String:
	if Watch.in_reach(s) and Watch.interact(s):
		checkpoint.emit()
		return ""
	if a.is_empty() or s.pos.distance_to(Vector2(a.p)) > 2.5:
		s.notify("Move closer to interact.")
		return ""
	var id: String = a.id
	var kind: String = a.kind
	if kind=="district":
		return Crossings.station(s,id)
	if kind=="fruit" and id=="apple":
		return Orchard.pluck(s,a.p)
	if kind=="stable" and Paddock.near_yard(s):
		return "go:stable:yard"
	if kind == "mine_station":
		var station: Dictionary = world.lookup(id)
		if station.is_empty() or station.get("kind") != kind or station.get("p") != a.get("p"):
			return ""
		return puzzle.act_station(s,id)
	if kind == "resource":
		var ready := id != "fish" and not eco.depleted(s,a.p)
		var reply := eco.gather(s,a.p,id)
		if ready and eco.depleted(s,a.p):
			if id == "bush" and s.mode == "field":
				berries_picked.emit(a.p)
			kitchen.forage(s,int(s.tile(a.p).region))
		return reply
	if kind == "block":
		if id == "flag":
			return "go:social:town"
		return "go:craft:at:%d:%d" % [a.p.x,a.p.y]
	if kind == "stairs":
		return stairs()
	if int(a.get("region",0)) > s.unlocked:
		s.notify("The next region is sealed.")
		return ""
	var story_action := story.interact(s,id)
	if story_action != "":
		return story_action
	if id == "dungeon0" and s.unlocked > 0:
		return "go:mines:lift"
	match kind:
		"washdoor":
			back_room()
			return ""
		"well": return "go:water:well" if s.story.get("water",false) else ""
		"ledger": return mines.inspect(s,a)
		"npc": return social.talk(s,id)
		"room": enter(id)
		"dungeon", "shadow", "rift":
			if id in ["rift","shadow"] or int(id.trim_prefix("dungeon")) >= 7:
				return beyond.visit(s,id)
			enter(id)
		"town": return "go:social:town" if id == "town0" else "go:root:city"
		"gate": s.notify(story.objective(s))
		"exit": leave()
		"bar": return "go:social:tavern"
		"market": return "go:social:shop"
		"treasure":
			if s.mode == "shadow_field": shadow_treasure(id)
			else: treasure()
		"shrine": return "go:puzzle:shrine"
		"chest": return "go:craft:chest"
		"hearth","bed": return "go:root:rest"
		"workbench","campfire","stove","furnace","brew": return "go:craft:recipes:" + id
		_: s.notify(story.objective(s))
	return ""

func candidates() -> Array[Dictionary]:
	var targets: Array[Dictionary] = []
	if Paddock.near_yard(s):
		targets.append({"kind":"stable","id":"stable","name":"Penny’s paddock","p":Paddock.YARD})
	for a: Dictionary in world.anchors:
		if a.kind == "npc" and (a.id == s.companion or a.id == Party.second_id(s)):
			continue
		if s.pos.distance_squared_to(Vector2(a.p)) <= SAFETY * SAFETY:
			targets.append(a)
	var here := Vector2i(s.pos.round())
	for dx: int in range(-2,3):
		for dy: int in range(-2,3):
			var p := here + Vector2i(dx,dy)
			if s.pos.distance_squared_to(Vector2(p)) > 4.41:
				continue
			if s.mode == "field" and s.blocks.has(p) and not s.blocks[p].is_empty():
				var id: String = s.blocks[p][0]
				for part: String in s.blocks[p]:
					if part not in ["roof","iron_beam","floor"]:
						id = part
				targets.append({"id":id, "kind":"block", "p":p, "name":id.capitalize()})
			var item: String = world.tile(p).object
			if ITEMS.has(item) and not eco.depleted(s,p):
				if item=="tree" and Orchard.ripe(s,p):
					targets.append({"id":"apple","kind":"fruit","p":p,"name":"Pick apples"})
				targets.append({"id":item,"kind":"resource","p":p,"name":ITEMS[item]})
	targets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _priority(a) < _priority(b))
	if targets.size() > 1 and s.mode in ["field","room"]:
		# Move just the default. Cycling retains every other target in proximity order.
		var preferred := _objective_index(targets)
		if preferred > 0:
			targets.push_front(targets.pop_at(preferred))
	return targets

func _objective_index(targets: Array[Dictionary]) -> int:
	var pin: String = s.flags.get("pin","") if s.mode == "field" else ""
	if pin != "":
		# A player-built bench may share the map anchor's ID.
		var pinned := targets.find(world.lookup(pin))
		if pinned >= 0:
			return pinned
	var goal := story.target(s)
	for i in targets.size():
		var id: String = targets[i].id
		# Both Thomas and Community Hall start the same arrival scene.
		if id == goal or (goal == "town0" and id == "thomas"):
			return i
	return -1

func _priority(a: Dictionary) -> float:
	var d := Vector2(a.p) - s.pos
	return d.length() - 0.28 * s.facing.dot(d.normalized()) - (0.95 if a.kind in ["room","town"] else 0.04 if a.kind=="fruit" else 0.0)
