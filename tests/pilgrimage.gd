extends SceneTree
## Full-session route. No scene fixtures, simulated rewards or position writes.
## Run ./godot --headless --path . --script res://tests/pilgrimage.gd -- [route] [seed] [difficulty] [extra_cycles]
## 0 = Sacrifice, 1 = Paradise, 2–4 = Ascension laws. UI input belongs to other tests.
const Session = preload("res://core/session.gd")
const State = preload("res://core/state.gd")
const Archive = preload("res://core/archive.gd")
const STEP := 1.0 / 60.0
const DIR := [Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT]
const GRIMM := ["forgive","trial","banish","trial","forgive"]
const PORT := ["guard","free","seekers","deceit","unity"]
const CHOICE := ["sacrifice","paradise","heal","mercy","haven"]
const END := ["sacrifice","paradise","ascension","ascension","ascension"]
const FOES := ["harvest","blight","stone","kraken","wyrm","sovereign","source"]

var world_seed := 1927
var route := 0
var cycles := 0
var stack_site := Vector2i.ZERO
var frozen: Dictionary = {}
var difficulty := 0
var floor_defeats := 0
var run := Session.new()
var s: State
var error := ""
var ticks := 0
var traveled := 0.0
var turns := 0
var shrines := 0
var visits := 0
var reloads := 0
var victories: Array[String] = []
var directory := "qa_walk_%s" % Crypto.new().generate_random_bytes(12).hex_encode()
var fixture := Archive.new(directory)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		route = int(args[0])
	if args.size() > 1:
		world_seed = int(args[1])
	if args.size() > 2:
		difficulty = int(args[2])
	if args.size() > 3:
		cycles = int(args[3])
	if cycles < 0 or cycles > 3 or difficulty not in [0,1,2] or route < 0 or route >= END.size() or DirAccess.dir_exists_absolute("user://" + directory):
		printerr("Invalid route or existing QA directory")
		quit(1)
		return
	var start := Time.get_ticks_msec()
	var initial_route := route
	for cycle: int in range(cycles+1):
		route = initial_route if cycle == 0 else (initial_route + cycle) % 3
		var old := s
		if old:
			frozen[old.slot] = _bytes(old.slot)
		run = Session.new()
		run.begin(2+2*cycle, world_seed+cycle, difficulty, old)
		s = run.s
		print("PILGRIMAGE difficulty=%d route=%d seed=%d slot=%d cycle=%d" % [difficulty,route,s.seed_value,s.slot,cycle])
		if old and not _fresh_branch(old):
			break
		if not _play() or not error.is_empty():
			_fail("Unexpected end of route")
			break
		if s.cycle > 0 and not _memory():
			break
		if not _intact():
			break
		print("DONE ending=%s day=%d level=%d hp=%d visits=%d shrines=%d kills=%d floors_with_kills=%d victories=%s leaves=%d research=%d song=%d" % [
			s.ending,s.day,s.level,s.hp,visits,shrines,s.battle.kills,floor_defeats,
			",".join(victories),s.story.leaves.size(),s.flags.get("research",0),s.story.song])
		visits = 0
		floor_defeats = 0
		victories.clear()
		shrines = 0
	if not error.is_empty():
		printerr("PILGRIMAGE FAIL ", error,"  at ", s.mode, "/", s.place, " F", s.floor_no,
			" ",s.pos," HP ", s.hp, " target ",run.story.target(s), " ticks ",ticks)
		printerr("Last notifications: ",s.messages.slice(-4))
		_cleanup()
		quit(1)
		return
	_cleanup()
	print("PILGRIMAGE PASS ending=%s extra_cycles=%d distance=%.1f ticks=%d puzzle_moves=%d reloads=%d elapsed_ms=%d" % [
		s.ending, cycles, traveled, ticks, turns, reloads, Time.get_ticks_msec() - start])
	quit(0)

func _bytes(slot: int) -> Array[PackedByteArray]:
	var result: Array[PackedByteArray] = []
	for copy: int in 2:
		var file := "user://%s/%d.%d.edilas" % [directory,slot,copy]
		if FileAccess.file_exists(file):
			result.append(FileAccess.get_file_as_bytes(file))
	return result

func _intact() -> bool:
	for slot: int in frozen:
		if frozen[slot].size() != 2 or _bytes(slot) != frozen[slot]:
			return _fail("Branch changed earlier record %d" % slot)
	return true

func _fresh_branch(old: State) -> bool:
	if old.ending.is_empty() or s.flags.get("prior_ending","") != old.ending or s.cycle != old.cycle + 1:
		return _fail("New Game + lost its origin")
	if s.level != old.level or s.xp != old.xp or s.mark.stats != old.mark.stats or s.mark.skills != old.mark.skills:
		return _fail("Training lost at branching")
	if not s.mark.wins.is_empty() or s.unlocked != 0 or not s.blocks.is_empty() or s.social.inn.total != 0:
		return _fail("New world retained old encounters or buildings")
	return true

func _memory() -> bool:
	if not _select("beyond","chronicle","page:cycle") or not _select("beyond","cycle","page:cycle_answer"):
		return _fail("Previous life has no closing page")
	if not _select("beyond","cycle_answer","answer:cycle:a") or s.flags.beyond.answer != "a":
		return _fail("Cycle answer did not take effect")
	return _resume()

func _cleanup() -> void:
	var path := "user://" + directory
	# Remove only the known synthetic records inside this invocation's new directory.
	for cycle: int in range(cycles+1):
		for copy: int in 2:
			var file := path.path_join("%d.%d.edilas" % [2+cycle*2,copy])
			if FileAccess.file_exists(file):
				DirAccess.remove_absolute(file)
	if DirAccess.dir_exists_absolute(path):
		DirAccess.remove_absolute(path)

func _fail(reason: String) -> bool:
	if error.is_empty():
		error = reason
	return false

func _resume() -> bool:
	if not fixture.write(s):
		return _fail("Save rejected: " + fixture.error)
	if fixture.occupied(1) or fixture.occupied(3):
		return _fail("Active slot leaked into another slot")
	var saved := Archive.new(directory).read_slot(s.slot)
	if not saved:
		return _fail("Load failed")
	# Compare all persisted fields per the State contract, not just a level.
	for prop: Dictionary in s.get_property_list():
		if prop.name == "messages":
			break
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and s.get(prop.name) != saved.get(prop.name):
			return _fail("Round trip changed " + str(prop.name))
	run = Session.new()
	run.restore(saved)
	s = run.s
	reloads += 1
	return true

func _tick(move: Vector2, attack: bool, guard: bool = false, imprint: bool = false) -> String:
	var origin := s.pos
	var walking := s.mode != "arena"
	var result := run.step(STEP, {"move":move,"aim":Vector2.ZERO,"attack":attack,
		"guard":guard,"jump":false,"switch":false,"heavy":false,"dodge":false,"imprint":imprint})
	ticks += 1
	if walking:
		var distance := origin.distance_to(s.pos)
		if distance > 0.5 or not s.pos.is_finite():
			_fail("Unexplained jump in exploration: " + str(origin) + " to " + str(s.pos))
		traveled += distance
	return result

# Search through the same cell solidity and region caps used by live collision.
# Route to a cardinal neighbour, or the front of a multi-cell building.
func _path(destination: Vector2i, radius: int) -> Array[Vector2i]:
	var begin := Vector2i(s.pos.round())
	var q: Array[Vector2i] = [begin]
	var prev := {begin:begin}
	var head := 0
	var path: Array[Vector2i] = []
	while head < q.size() and head < 9000:
		var point := q[head]
		head += 1
		var relative := (point - destination).abs()
		if relative.x + relative.y <= radius:
			while point != begin:
				path.push_front(point)
				point = prev[point]
			return path
		for dir: Vector2i in DIR:
			var next := point + dir
			if not prev.has(next) and not run.blocked(next):
				q.append(next)
				prev[next] = point
	_fail("No walkable path from %s to %s" % [begin, destination])
	return path

func _walk(p: Vector2i, radius: int) -> bool:
	if not error.is_empty():
		return false
	var cells := _path(p, radius)
	if not error.is_empty():
		return false
	for cell: Vector2i in cells:
		var goal := Vector2(cell)
		for frame: int in 180:
			if s.pos.distance_to(goal) < 0.085:
				break
			var strike := false
			var guard := false
			for mob: Dictionary in s.battle.mobs:
				if s.pos.distance_squared_to(mob.p) <= 3.6:
					strike = true
				if mob.tell > 0.0 and mob.tell < 0.06:
					guard = true
			var next := _tick(s.pos.direction_to(goal),strike and not guard,guard)
			if not error.is_empty() or not next.is_empty():
				return _fail("Unexpected traversal event " + next)
			if frame == 179:
				return _fail("Stalled from %s toward %s" % [s.pos,goal])
	return true

func _use(id: String) -> String:
	if not error.is_empty():
		return ""
	var anchor := run.world.lookup(id)
	if anchor.is_empty():
		_fail("Missing anchor " + id)
		return ""
	if not _walk(anchor.p, 2 if anchor.kind in ["room","town"] else 1):
		return ""
	for candidate: Dictionary in run.candidates():
		if candidate.id == id:
			visits += 1
			return run.interact(candidate)
	_fail("Not selectable after walking to " + id)
	return ""

func _open(id: String, expected: String) -> bool:
	var receipt := _use(id)
	return (error.is_empty() and receipt == expected) or _fail("%s expected %s, got %s" % [id,expected,receipt])

func _choice(page: String, id: String) -> String:
	if not error.is_empty():
		return ""
	var data := run.story.panel(s,page)
	var available: Array[String] = []
	for entry: Dictionary in data.rows:
		available.append(entry.id)
		if entry.id == id:
			if id.begins_with("page:") or id.begins_with("do:") or id in ["back","close"]:
				return id
			return run.story.act(s,id)
	_fail("Missing choice %s in %s, available %s" % [id,page,available])
	return ""

func _solve() -> bool:
	if not _open("shrine","go:puzzle:shrine"):
		return false
	for move: int in 36:
		var panel := run.puzzle.panel(s,"shrine")
		var hint := ""
		for row: Dictionary in panel.rows:
			if row.id == "guide":
				hint = row.detail
		var command := ""
		for row: Dictionary in panel.rows:
			if row.id.begins_with("move:") and row.label == hint:
				command = row.id
		if command == "":
			return _fail("No legal shrine move for the Mark's hint " + hint)
		var result := run.puzzle.act(s,command)
		turns += 1
		if run.puzzle.solved(s):
			shrines += 1
			return result == "close" or _fail("Solved shrine kept its modal")
	return _fail("Shrine took more than 36 moves")

func _fight(id: String) -> String:
	run.fight(id)
	if s.mode != "arena" or s.place != id:
		_fail("Arena did not start " + id)
		return ""
	var start := ticks
	var dealt := false
	var seals := 0
	var phases: Dictionary = {}
	var result := ""
	for frame: int in 14400:
		var arena := s.arena
		var guard: bool = arena.state == "tell" and arena.until <= (0.125 if difficulty == 0 else 0.056)
		var distance: float = arena.bx - arena.x
		var side := signf(distance) if absf(distance) > 39.0 else 0.0
		phases[arena.phase] = true
		var resonate: bool = route == 4 and id == "source" and arena.phase == 4 and arena.state != "shift" and seals < 5
		result = _tick(Vector2(side,0), not guard, guard, resonate)
		if s.mode != "arena":
			break
		if id == "source":
			seals = int(arena.get("seals",0))
		if arena.life < arena.maximum:
			dealt = true
		if frame == 45 and id == "slime" and not _resume():
			return ""
	if not dealt or s.mode == "arena" or result == "go:root:retry":
		_fail("Boss stalled or lost: %s, %s" % [id,result])
		return ""
	if id == "source" and (phases.size() != 4 or seals != 5):
		_fail("Source defeated without all four phases and five seals")
		return ""
	victories.append(id)
	print("  %s won in %d ticks -> %s" % [id,ticks-start,result])
	return result

func _select(module: String, page: String, pattern: String) -> bool:
	var book: Dictionary = run.modules[module].panel(s,page)
	for row: Dictionary in book.rows:
		var id: String = row.id
		if id.match(pattern):
			if not id.begins_with("page:") and not id.begins_with("do:"):
				run.modules[module].act(s,id)
			return true
	return _fail("Missing action %s in %s/%s" % [pattern,module,page])

func _build() -> bool:
	var found := false
	for y: int in range(3,6):
		for x: int in range(-5,3):
			var site := Vector2i(x,y)
			if run.craft.can_place(s,site,"floor").is_empty():
				stack_site = site
				found = true
				break
		if found:
			break
	if not found or run.blocked(stack_site):
		return _fail("No Haven plot available")
	for part: String in ["floor","wall","roof"]:
		if not _select("craft","build","do:build:" + part) or not run.craft.place_block(s,stack_site,part):
			return _fail("Could not place " + part)
		if run.blocked(stack_site) != (part != "floor"):
			return _fail("Collision did not match placed " + part)
	return true

func _home() -> bool:
	if _choice("intro","close") != "close" or not _build():
		return false
	if not _open("home","") or not _open("hearth","go:story:ember") or not _resume():
		return false
	if not _open("stove","go:craft:recipes:stove") or not _select("craft","recipes:stove","page:recipe:stew"):
		return false
	if not _select("craft","recipe:stew","make:stew:1:0:*"):
		return false
	if s.count("carrot") != 0:
		return _fail("Stew did not consume the carrot")
	if not _open("exit","") or not _open("well","go:story:water"):
		return false
	if not _open("shop","") or not _open("market","go:social:shop"):
		return false
	var money := s.gold
	var seeds := s.count("seed")
	var quote := 0
	for row: Dictionary in run.social.panel(s,"shop").rows:
		if row.id.match("cash:*:buy:seed:*"):
			quote = int(row.id.get_slice(":",6))
	if quote <= 0 or (s.cycle == 0 and quote != 15):
		return _fail("Unexpected seed quote %d" % quote)
	if not _select("social","shop","cash:*:buy:seed:*") or s.count("seed") != seeds+1 or s.gold != money-quote:
		return _fail("Haven seed purchase did not reconcile")
	var kills_before_walk: int = s.battle.kills
	if not _open("exit","") or not _open("tavern","") or not _open("bar","go:social:tavern"):
		return false
	# The walk can cross a spawn. Ordinary Haven foes pay 2g each.
	var loot: int = 2 * (s.battle.kills - kills_before_walk)
	var before_service := money - quote + loot
	if s.gold != before_service:
		return _fail("Haven walk expected %dg after %dg loot, got %dg" % [before_service,loot,s.gold])
	if not _select("social","tavern","page:list") or not _select("social","list","bar:*:list:stew*"):
		return false
	if not _select("social","tavern","bar:*:seat:*") or not _resume():
		return false
	if not _select("social","tavern","bar:*:serve:stew*") or not _select("social","tavern","bar:*:wash:*"):
		return false
	var inn: Dictionary = s.social.inn
	if inn.dirty != 0 or inn.total != 1 or not inn.stock.is_empty() or inn.today.tips <= 0 or s.gold != before_service + inn.today.paid + inn.today.tips:
		return _fail("Tavern service and ledger did not reconcile")
	print("  Haven purchase=-%dg loot=%dg stew=%dg tips=%dg net=%dg" % [quote,loot,inn.today.paid,inn.today.tips,s.gold-money])
	if not _open("exit","") or not _open("lily","go:social:npc:lily") or not _open("eldric","go:social:npc:eldric"):
		return false
	if not _open("furnace","go:craft:recipes:furnace"):
		return false
	if not _open("dungeon0","go:story:brief:0") or not _open("gate0","go:story:blocked"):
		return false
	return true

func _use_at(id: String, at: Vector2i) -> String:
	if not _walk(at, 1):
		return ""
	for candidate: Dictionary in run.candidates():
		if candidate.p == at and candidate.id == id:
			visits += 1
			return run.interact(candidate)
	_fail("Could not interact with " + id + " at " + str(at))
	return ""

func _meals(id: String) -> int:
	var total := 0
	for item: String in s.bag:
		if item.get_slice("@",0) == id:
			total += s.count(item)
	return total

# Give the crews a truce meal made from a crop and a timed, persisted brew.
func _unity() -> bool:
	if not _walk(Vector2i(-5,4),1) or not _select("craft","build","do:build:garden"):
		return false
	var plot := Vector2i.MAX
	for py: int in range(3,10):
		for px: int in range(-8,0):
			var site := Vector2i(px,py)
			if run.craft.can_place(s,site,"garden").is_empty():
				plot = site
				break
		if plot != Vector2i.MAX:
			break
	if plot == Vector2i.MAX or not run.craft.place_block(s,plot,"garden"):
		return _fail("No garden for the truce")
	var panel := "at:%d:%d" % [plot.x,plot.y]
	if _use_at("garden",plot) != "go:craft:" + panel:
		return _fail("New garden was not selectable")
	if not _select("craft",panel,"plant:*") or not _select("craft",panel,"water:*"):
		return false
	if not _open("home","") or not _open("bed","go:root:rest"):
		return false
	run.rest()
	if not _resume() or s.day != 2 or not _open("exit",""):
		return _fail("Bed did not advance to day two")
	if _use_at("garden",plot) != "go:craft:" + panel or not _select("craft",panel,"harvest:*"):
		return _fail("No harvest after returning")
	var before := s.count("herb")
	_use_at("herb",Vector2i(-8,4))
	if s.count("herb") <= before or s.count("carrot") < 1:
		return _fail("Could not gather truce ingredients")
	if not _open("tavern","") or not _open("brew","go:craft:recipes:brew"):
		return false
	if not _select("craft","recipes:brew","page:recipe:tonic") or not _select("craft","recipe:tonic","make:tonic:1:0:*"):
		return false
	if s.craft.jobs.is_empty() or not _resume():
		return _fail("Tonic did not start")
	if not _open("stove","go:craft:recipes:stove") or not _select("craft","recipes:stove","page:recipe:stew"):
		return false
	if not _select("craft","recipe:stew","make:stew:1:0:*") or not _open("brew","go:craft:recipes:brew"):
		return false
	for frame: int in 800:
		if s.craft.jobs["tavern:brew"].done:
			break
		if _tick(Vector2.ZERO,false) != "":
			return _fail("Unplanned interruption during brewing")
	if not _resume() or not _select("craft","recipes:brew","claim:brew"):
		return false
	if _meals("tonic") != 1 or _meals("stew") != 1 or not s.craft.jobs.is_empty():
		return _fail("Missing truce provisions")
	return _open("exit","")

func _ritual() -> bool:
	if not _open("altar","go:story:altar"):
		return false
	for i: int in 3:
		var result := _choice("altar","seal:%d" % i)
		if s.story.seals != i+1 or result != ("page:renewal" if i == 2 else "page:altar"):
			return _fail("Altar seal failed at %d" % i)
		if i == 1 and not _resume():
			return false
	if not _open("altar","go:story:renewal") or not _open("dungeon0",""):
		return false
	if s.floor_no != 5 or not _open("spirit","go:story:spirit:0") or not _open("exit",""):
		return _fail("Fifth floor did not retain unlocked chamber")
	if not _open("home","") or not _open("hearth","go:root:rest") or not _open("exit",""):
		return false
	if not _open("rosalind","go:social:npc:rosalind") or s.story.leaves.size() != 12 or s.flags.get("research",0) != 5:
		return _fail("Journal or research incomplete")
	return true

# Follow the nearest enemy through the same collision grid as the pilgrim.
# If line of sight is blocked, take a walkable route to its latest known tile.
func _clear() -> bool:
	for _frame: int in 2400:
		if run.combat.cleared(s):
			return true
		var target: Dictionary = {}
		var best := INF
		var guard := false
		for mob: Dictionary in s.battle.mobs:
			var d := s.pos.distance_to(mob.p)
			if d < best:
				target = mob
				best = d
			if mob.tell > 0 and mob.tell < 0.072:
				guard = true
		var move := Vector2.ZERO
		if target:
			var toward := s.pos.direction_to(target.p)
			if not Session.Body.visible(s,s.pos,target.p):
				if not _walk(Vector2i(target.p.round()), 1):
					return false
				continue
			if best > 1.1:
				move = toward
		var result := _tick(move,best < 1.9 and not guard,guard)
		if result != "" or not error.is_empty():
			return _fail("Unexpected event in combat: " + result)
	return _fail("Could not clear a single foe on this floor")

func _train() -> bool:
	if s.level < 3:
		return true
	while s.mark.points >= 3:
		var before: int = s.mark.points
		var promote: String = "vit" if int(s.mark.stats.get("vit",0)) * 2 < int(s.mark.stats.get("str",0)) else "str"
		if not _select("mark","focus","focus:" + promote) or s.mark.points != before - 3:
			return _fail("Failed to train " + promote)
	return true

func _dungeon(i: int) -> bool:
	var id := "dungeon%d" % i
	if not _open(id,""):
		return false
	var floors := run.world.floors(id)
	for floor_no: int in range(1,floors+1):
		if s.place != id or s.mode != "dungeon" or s.floor_no != floor_no:
			return _fail("Incorrect dungeon entry for %s F%d" % [id,floor_no])
		if not _solve():
			return false
		if floor_no == 1:
			var gold := s.gold
			if not _open("treasure","") or s.gold < gold + 15:
				return _fail("Provision cache failed")
			var after := s.gold
			if not _open("treasure","") or s.gold != after:
				return _fail("Cache paid twice")
			if not _resume():
				return false
		if difficulty > 0 and (not _train() or not _clear()):
			return false
		if run.combat.cleared(s):
			floor_defeats += 1
		if s.hp + 25 < s.max_hp and s.count("poultice") > 0:
			var hp := s.hp
			if not _select("craft","bag","eat:poultice") or s.hp <= hp:
				return _fail("Poultice did not heal")
		var event := _use("stairs")
		if floor_no < floors:
			if event != "":
				return _fail("Unexpected detour on stairs " + event)
		else:
			if i == 0 and event == "do:boss:slime":
				event = _fight("slime")
			if event != "go:story:found:%d" % i or not s.story.clears.has(i):
				return _fail("Missing clear or relic: " + event)
			if _choice("found:%d" % i,"do:exit") != "do:exit":
				return false
			run.leave()
	return s.mode == "field" or _fail("Could not return from %s" % id)

func _gate(i: int) -> bool:
	var id := "gate%d" % i
	if i == 6:
		if not _open(id,"go:story:herald") or _choice("herald","fight:herald") != "do:boss:herald":
			return _fail("No Herald duel")
		if _fight("herald") != "go:story:herald_down" or not _resume():
			return _fail("Herald did not open the final fight")
	var page := "gate:%d" % i
	if not _open(id,"go:story:" + page):
		return false
	if i == 5 and route == 1:
		if _choice(page,"deal") != "go:story:pact" or not s.flags.get("deal",false):
			return _fail("Sovereign deal did not unlock the road")
	else:
		var boss: String = FOES[i]
		if _choice(page, "fight:" + boss) != "do:boss:" + boss:
			return _fail("Failed to dispatch " + boss)
		if _fight(boss) != "go:story:after:%d" % i:
			return _fail("Failed to defeat " + boss)
	if i < 6 and (s.chapter != i+2 or s.unlocked != i+1):
		return _fail("Gate failed to advance the chapter")
	if i == 6 and not s.story.get("source",false):
		return _fail("Source victory missing")
	return _resume()

func _epilogue() -> bool:
	if _choice("journal","page:fate") != "page:fate":
		return false
	var page := "fate"
	if route >= 2:
		if _choice(page,"page:laws") != "page:laws":
			return false
		page = "laws"
	var key: String = CHOICE[route]
	if _choice(page,"page:confirm:"+key) != "page:confirm:"+key:
		return false
	if _choice("confirm:"+key,"choose:"+key) != "page:ending:0" or s.ending != END[route]:
		return _fail("Did not receive requested ending " + key)
	if route >= 2 and s.flags.get("law","") != key:
		return _fail("Chosen law was not retained")
	for i: int in 8:
		var panel := run.story.panel(s,"ending:%d" % i)
		if panel.rows.is_empty() or panel.body.is_empty():
			return _fail("Incomplete ending page")
		var first: String = panel.rows[0].id
		if first == "return":
			if _choice("ending:%d" % i,"return") != "do:home":
				return _fail("Could not return to Haven")
			run.go_home()
			break
		if first != "page:ending:%d" % (i+1):
			return _fail("Unreachable ending page")
	if s.region != 0 or s.mode != "field" or not _resume():
		return _fail("Ending did not lead back to Haven")
	if s.blocks.get(stack_site,[]) != ["floor","wall","roof"] or not run.blocked(stack_site):
		return _fail("Endgame lost built wall or its collision")
	if not _open("tavern","") or not _open("bar","go:social:tavern") or s.story.song != 13:
		return _fail("Final ballad missing")
	if s.social.inn.total != 1 or not _open("exit","") or not _resume():
		return _fail("Lost access to tavern or ledger")
	return true

func _play() -> bool:
	if not _home() or (route == 4 and not _unity()):
		return false
	for i: int in 7:
		print("  chapter=%d level=%d hp=%d kills=%d" % [s.chapter,s.level,s.hp,s.battle.kills])
		if not _open("town%d" % i,"go:story:arrival:%d" % i):
			return false
		if i == 3:
			if _choice("arrival:3","page:harbor") != "page:harbor":
				return false
			if _choice("harbor",PORT[route]) != "page:verdict:" + PORT[route]:
				return _fail("Port choice did not apply")
			if route == 4 and (_meals("tonic") != 0 or _meals("stew") != 0):
				return _fail("Truce did not consume the two dishes")
		if not _open("ruin%d" % i,"go:story:ruin:%d" % i):
			return false
		if not _dungeon(i):
			return false
		if i == 0 and not _ritual():
			return false
		if i == 2:
			if not _open("town2","go:story:betrayal"):
				return false
			if _choice("betrayal",GRIMM[route]) != "page:verdict:" + GRIMM[route]:
				return _fail("Betrayal choice did not apply")
		if difficulty > 0 and not _train():
			return false
		if not _gate(i):
			return false
	if s.flags.get("betrayal","") != GRIMM[route] or s.flags.get("faction","") != PORT[route]:
		return _fail("Political consequences lost")
	if shrines != 26 or s.story.ruins.size() != 7 or s.story.clears.size() != 7 or s.battle.kills == 0:
		return _fail("Incomplete traversal or no actual kills")
	if difficulty > 0 and floor_defeats != shrines:
		return _fail("Gate skipped a mandatory floor victory")
	if victories.size() != (8 if route == 1 else 9):
		return _fail("Missing boss")
	return _epilogue()
