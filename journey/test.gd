extends SceneTree

const State = preload("res://core/state.gd")
const Eco = preload("res://journey/ecology.gd")
const Nodes = preload("res://journey/nodes.gd")
const Pressure = preload("res://journey/pressure.gd")
const Craft = preload("res://craft/craft.gd")
const World = preload("res://world/world.gd")
const POND := Vector2i(4,6)
const WOOD := Vector2i(-9,4)
var eco := Eco.new()
var craft := Craft.new()
var world := World.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	_nodes()
	_fishing()
	_exposure()
	_places()
	_text()
	print("ECOLOGY %d checks, %d failed" % [checks,failures])
	quit(0 if failures == 0 else 1)

func _check(test: bool, message: String) -> void:
	checks += 1
	if not test:
		printerr("FAIL   " + message)
		failures += 1

func _fresh() -> State:
	var s := State.new()
	world.configure(s)
	eco.bind(world)
	s.tile_fn = world.tile
	s.mod_fn = craft.bonus
	s.trade_fn = craft.trade
	s.award_fn = _credit
	craft.start(s)
	eco.start(s)
	return s

func _credit(s: State, skill: String, amount: int) -> void:
	s.xp += amount
	s.flags[skill] = int(s.flags.get(skill,0)) + 1

func _nodes() -> void:
	var s := _fresh()
	s.pos = WOOD + Vector2i.RIGHT
	s.bag.clear()
	s.stamina = 0
	eco.gather(s,WOOD,"tree")
	_check(s.bag.is_empty() and not eco.depleted(s,WOOD), "Zero stamina")
	s.stamina = 10
	for i: int in 36:
		s.bag[str(i)] = 98
	eco.gather(s,WOOD,"tree")
	_check(s.stamina == 10 and s.bag.size() == 36 and not eco.depleted(s,WOOD), "Pack full")
	s.bag = {"prospector_pick":1}
	eco.gather(s,WOOD,"ore")
	_check(s.stamina == 10 and s.bag.size() == 1, "Wrong tool or object")
	eco.gather(s,WOOD,"tree")
	_check(s.stamina == 2 and s.count("wood") >= 4 and eco.depleted(s,WOOD) and s.xp == 8, "Gain and claim")
	s.stamina = 100
	var before := s.bag.duplicate()
	eco.gather(s,WOOD,"tree")
	_check(s.bag == before and s.stamina == 100 and s.xp == 8, "Once per node")
	s.depleted = bytes_to_var(var_to_bytes(s.depleted))
	s.day = 3
	eco.day(s)
	_check(eco.depleted(s,WOOD), "Depletion persisted")
	s.day = 4
	s.pos = Vector2(WOOD) + Vector2(0.6,0.6)
	eco.day(s)
	_check(eco.depleted(s,WOOD), "Do not grow a solid node beneath player")
	s.pos = WOOD + Vector2i.RIGHT
	s.day = 5
	eco.day(s)
	_check(not eco.depleted(s,WOOD) and s.depleted.is_empty(), "Tree regrew")
	s.pos = Vector2.ZERO
	eco.gather(s,WOOD,"tree")
	_check(s.bag == before, "Too far to chop")
	s.pos = Vector2(WOOD) + Vector2(2,0)
	s.block_fn = func(p: Vector2i) -> bool: return p == WOOD + Vector2i.RIGHT
	eco.gather(s,WOOD,"tree")
	_check(s.bag == before and not eco.depleted(s,WOOD),"Through-wall gathering")
	s.block_fn = Callable()
	s.mode = "dungeon"
	s.place = "dungeon0"
	world.configure(s)
	var ore := Vector2i.ZERO
	for p: Vector2i in world.interior.cells:
		if world.tile(p).object == "ore":
			ore = p
			break
	s.pos = ore + Vector2i.RIGHT
	eco.gather(s,ore,"ore")
	_check(eco.depleted(s,ore) and s.count("crystal") == 1 and s.count("stone") == 2, "Mine includes crystal")
	s.floor_no = 2
	_check(not eco.depleted(s,ore), "Isolated floors")
	s.floor_no = 1
	_check(eco.depleted(s,ore), "Return to mined node")
	s.mode = "field"
	s.place = ""
	_check(not eco.depleted(s,ore), "Isolated field")
	s.mode = "dungeon"
	s.place = "rift"
	s.flags.rift_tier = 74
	s.depleted[Nodes.key(s,ore)] = s.day + 2
	s.flags.rift_tier = 75
	_check(not eco.depleted(s,ore),"Rift regrowth belongs to one tier")
	s.flags.rift_tier = 74
	_check(eco.depleted(s,ore),"Same rift retains depletion")

func _safe_row(s: State) -> String:
	for row: Dictionary in eco.panel(s,"fish").rows:
		if row.id.begins_with("line:") and not row.detail.contains("escapes"):
			return row.id
	return ""

func _land(s: State) -> String:
	for i: int in 8:
		var cmd := _safe_row(s)
		if cmd == "":
			return "no safe move"
		if eco.act(s,cmd) == "close":
			return cmd
	return "too many moves"

func _fishing() -> void:
	for i: int in 60:
		var s := _fresh()
		s.difficulty = i % 3
		s.seed_value = i
		s.weather = "rain"
		s.pos = POND + Vector2i.UP
		var deep := i % 2 == 1
		var branch := 1 if deep else 0
		_check(eco.gather(s,POND,"fish") == "go:eco:fish", "Reach millpond")
		var cmd: String = eco.panel(s,"fish").rows[branch].id
		eco.act(s,cmd)
		eco.act(s,cmd)
		_check(s.flags.eco.cast.turn == 1, "Duplicate cast ignored")
		s.flags = bytes_to_var(var_to_bytes(s.flags))
		_check(eco.gather(s,POND,"fish") == "go:eco:fish" and s.flags.eco.cast.turn == 1, "Same cast after load")
		var finish := _land(s)
		_check(finish.begins_with("line:") and s.count("fish") == 1 and s.stamina == 94, "Catch landed %d" % i)
		_check(s.count("essence") == int(deep) and eco.depleted(s,POND), "Rare catch and depletion")
		eco.act(s,finish)
		_check(s.count("fish") == 1 and s.flags.fishing == 1,"Duplicate catch ignored")
	var full := _fresh()
	full.pos = POND + Vector2i.UP
	full.bag.clear()
	for i: int in 36:
		full.bag[str(i)] = 1
	eco.gather(full,POND,"fish")
	eco.act(full,eco.panel(full,"fish").rows[0].id)
	_land(full)
	_check(not eco.depleted(full,POND) and full.xp == 0 and full.stamina == 100, "Net holds full pack catch")
	full.bag.clear()
	eco.gather(full,POND,"fish")
	_land(full)
	_check(full.count("fish") == 1 and eco.depleted(full,POND), "Collect retained catch")
	var lost := _fresh()
	lost.pos = POND + Vector2i.UP
	lost.weather = "rain"
	eco.gather(lost,POND,"fish")
	eco.act(lost,eco.panel(lost,"fish").rows[1].id)
	for i: int in 5:
		var cmd: String = eco.panel(lost,"fish").rows[0].id
		if eco.act(lost,cmd) == "close":
			break
	_check(int(lost.flags.eco.log.lantern.lost) + int(lost.flags.eco.log.lantern.caught) == 1, "Record catch outcome")

func _exposure() -> void:
	var first: Array = []
	for hz: int in [30,60,120]:
		var s := _fresh()
		s.region = 2
		s.unlocked = 2
		s.pos = Vector2(69,20)
		for i: int in hz * 90:
			eco.tick(s,1.0 / hz)
		var result := [s.hp,s.exposure,s.flags.eco.nerve,s.messages.size()]
		_check(s.exposure == 100 and s.hp < 100 and s.messages.size() >= 3, "Warn then burn at %d" % hz)
		if first.is_empty():
			first = result
		_check(result == first,"Exposure across FPS")
		s.blocks[Vector2i(s.pos)] = ["roof"]
		eco.tick(s,10)
		_check(s.hp == float(first[0]) and s.exposure == 0 and s.flags.corruption == 0.0, "Cover cools")
	var state := _fresh()
	state.region = 2
	state.unlocked = 2
	state.pos = Vector2(69,20)
	eco.tick(state,5)
	var base := state.exposure
	eco.rest(state)
	state.modifiers.resistance = 0.5
	eco.tick(state,5)
	_check(is_equal_approx(state.exposure,base * 0.5),"Mitigation")
	eco.rest(state)
	state.modifiers.clear()
	state.ending = "sacrifice"
	eco.tick(state,5)
	_check(state.exposure < base*0.5,"Sacrifice")
	state.flags.law = "haven"
	for y: int in range(-4,5):
		if world.tile(Vector2i(80,y)).ground == "road":
			state.pos = Vector2(80,y)
			break
	eco.tick(state,1)
	_check(state.exposure == 0,"Roads warded")
	state.pos = Vector2(69,20)
	state.difficulty = 0
	eco.tick(state,1000)
	_check(state.hp == 100 and state.exposure == 100, "Story cannot die of exposure")
	state.bag = {"herb":2,"crystal":1}
	_check(eco.act(state,"plant") == "close" and state.bag.is_empty(),"Ward transaction")
	state.bag = {"herb":2,"crystal":1}
	eco.act(state,"plant")
	eco.tick(state,10)
	_check(state.flags.eco.wards.size() == 1 and state.exposure == 0 and state.count("herb") == 2,"Ward no overlap")
	state.day = 4
	eco.day(state)
	eco.tick(state,1)
	_check(state.exposure > 0 and state.flags.eco.wards.is_empty(),"Ward expiry")

func _places() -> void:
	var s := _fresh()
	s.unlocked = 6
	s.mode = "dungeon"
	s.place = "shadow"
	s.region = 5
	world.configure(s)
	s.pos = world.spawn()
	eco.tick(s,1)
	_check(s.exposure == 0,"Safe shadow arrival")
	s.hp = 30
	for p: Vector2i in world.interior.cells:
		if world.tile(p).ground == "hazard":
			s.pos = p + Vector2i.LEFT
			break
	eco.tick(s,1)
	_check(s.hp == 32 and eco.status(s).contains("Fissure"),"Shadow inverted")
	s.region = 3
	s.place = "dungeon3"
	world.configure(s)
	s.pos = world.interior.hostiles.front()
	eco.tick(s,2)
	_check(s.exposure > 0 and eco.status(s).begins_with("Air"), "Submersion")
	s.region = 4
	s.place = "dungeon4"
	s.minute = 491
	world.configure(s)
	s.pos = world.interior.hostiles.front()
	eco.tick(s,2)
	var high := s.exposure
	s.minute = 510
	eco.tick(s,2)
	_check(s.exposure < high and eco.status(s).contains("Quiet"), "Echo cycle")
	s.region = 1
	s.place = "dungeon1"
	world.configure(s)
	s.pos = world.interior.hostiles.front()
	eco.rest(s)
	eco.tick(s,5)
	var spore := s.exposure
	eco.rest(s)
	s.story.clears = {1:true}
	eco.tick(s,5)
	_check(spore > 0.0 and s.exposure < spore*0.5, "Purified grove")

func _text() -> void:
	var s := _fresh()
	s.unlocked = 6
	var before := var_to_bytes(s.flags)
	for page: String in ["guide","regions","ward","gather","provisions","fish","creel","fishnote:glass"]:
		var screen := eco.panel(s,page)
		_check(screen.body != "" and not screen.rows.is_empty(), "Panel body " + page)
		var ids: Dictionary = {}
		for row: Dictionary in screen.rows:
			_check(not ids.has(row.id),"Unique button " + row.id)
			ids[row.id] = true
	_check(before == var_to_bytes(s.flags), "Pages are read-only")
	var weather: Dictionary = {}
	for d: int in range(1,113):
		var prediction := Pressure.forecast(s.seed_value,d)
		s.day = d
		eco.day(s)
		weather[s.weather] = true
		_check(s.weather == prediction, "Forecast day %d" % d)
	_check(weather.size() == 5, "Seasonal weather repertoire")
