extends SceneTree

const State = preload("res://core/state.gd")
const Archive = preload("res://core/archive.gd")
const World = preload("res://world/world.gd")
const Craft = preload("res://craft/craft.gd")
const Book = preload("res://craft/book.gd")
const Build = preload("res://craft/building.gd")
const Stock = preload("res://craft/stock.gd")
const Works = preload("res://craft/workshop.gd")
const Home = preload("res://craft/home.gd")
const FieldCombat = preload("res://combat/combat.gd")
const ArenaFighter = preload("res://arena/fighter.gd")
const ArsenalCatalog = preload("res://combat/catalog.gd")
const CONSTRUCTION := Vector2i(-6,7)
var s: State
var craft := Craft.new()
var world := World.new()
var checks := 0
var failures := 0
var xp := 0
var folder := "craft_" + str(OS.get_process_id()) + "_" + str(Time.get_ticks_usec())
var archive := Archive.new(folder)

func _initialize() -> void:
	_instant()
	_jobs()
	_house()
	_garden()
	_meals()
	_automation()
	_menus()
	_smithy()
	_smithing_choices()
	_pipeline()
	_conditions()
	_data()
	_seasonal()
	_more_meals()
	var path := "user://" + folder
	for file: String in DirAccess.get_files_at(path):
		if file.ends_with(".edilas"):
			DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
	print("CRAFT: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))

func expect(valid: bool, msg: String) -> void:
	checks += 1
	if not valid:
		failures += 1
		printerr("FAILED " + msg + " / " + str(s.messages.slice(-2)))

func fresh(slot: int = 1) -> void:
	s = State.new()
	s.slot = slot
	wire()
	craft.start(s)
	s.pos = Vector2(CONSTRUCTION) + Vector2.DOWN
	xp = 0

func wire() -> void:
	world.configure(s)
	s.trade_fn = craft.trade
	s.award_fn = func(_state: State, _skill: String, value: int) -> void: xp += value
	s.tile_fn = world.tile
	s.block_fn = func(p: Vector2i) -> bool: return craft.solid(s,p) or (world.tile(p).solid and "bridge" not in s.blocks.get(p,[]))
	s.near_fn = func(id: String) -> bool:
		for anchor: Dictionary in world.anchors:
			if anchor.id == id and Vector2(anchor.p).distance_to(s.pos) <= 2.4:
				return true
		if s.mode == "field":
			for p: Vector2i in s.blocks:
				if id in s.blocks[p] and Works.nearby(s,p):
					return true
		return false

func reload_slot() -> void:
	expect(archive.write(s), "archive write " + archive.error)
	var loaded := archive.read_slot(s.slot)
	expect(loaded != null and loaded.bag == s.bag and loaded.craft == s.craft and loaded.blocks == s.blocks, "archive equality " + archive.error)
	if loaded != null:
		s = loaded
		wire()

func fill(items: Dictionary, slots: int = 36) -> void:
	for i: int in slots - Stock.slots(items):
		items["spacer%d" % i] = 1

func _instant() -> void:
	fresh()
	var drops := {}
	drops.ore = 2
	expect(s.trade({},drops) and s.bag.find_key(2) is String and s.count("ore") == 2, "StringName yields converted")
	var start := s.bag.duplicate()
	craft.start(s)
	expect(s.bag == start, "starter grant once")
	fill(s.bag)
	var prior := s.bag.duplicate()
	expect(not Works.make(s,"trail_mix",1,false,1) and prior == s.bag and xp == 0, "01 reject full")
	s.bag = {"berry":9, "trail_mix":98}
	fill(s.bag)
	prior = s.bag.duplicate()
	expect(not Works.make(s,"trail_mix",3,false,1) and prior == s.bag, "02 reject partial")
	s.bag = {"berry":2}
	fill(s.bag)
	expect(Works.make(s,"trail_mix",1,false,1) and s.count("berry") == 0 and s.count("trail_mix") == 1, "03 can use freed slot")
	expect(not s.trade({"missing":1},{"apple":1},5) and s.gold == 90, "failed transaction cannot grant gold")
	expect(not s.trade({}, {}, -91) and s.gold == 90, "cannot spend more gold than owned")
	expect(not s.trade({}, {"wood":1.1}) and not s.trade({"wood":-1}, {}), "bad quantities rejected")
	s.bag = {"herb":1, "carrot":3}
	expect(not Works.make(s,"stew",1,false,2), "09 no nearby stove")
	expect(craft.place_block(s, CONSTRUCTION, "stove") == false, "construction material gate")
	s.bag.merge({"wood":6,"stone":6})
	expect(craft.place_block(s, CONSTRUCTION, "stove"), "build stove")
	prior = s.bag.duplicate()
	expect(not Works.make(s,"stew",1,true,2) and prior == s.bag, "07 repeated herb shortage")
	s.bag["herb"] = 7
	expect(Works.make(s,"stew",3,true,2) and s.count("herb") == 1 and s.count("stew@1") == 3, "08 exact batch and quality")
	s.bag["carrot"] = 1
	expect(not Works.make(s,"stew",1,false,2) and s.count("carrot") == 1, "13 duplicate token")
	for qty: Variant in [0,-1,0.4,INF,NAN,100,100000000]:
		expect(not Works.make(s,"stew",qty,false,3), "11 invalid batch")
	expect(not Works.make(s,"fake",1,false,3), "11 unknown recipe")
	expect(not Works.make(s,"stew",1,false,3,Vector2i(7,-1)), "09 wrong station")
	s.pos += Vector2(4,0)
	expect(not Works.make(s,"stew",1,false,3,CONSTRUCTION), "09 out of reach")
	s.pos -= Vector2(4,0)
	expect(craft.place_block(s,CONSTRUCTION,"remove"), "remove stove")
	expect(not Works.make(s,"stew",1,false,3,CONSTRUCTION), "09 demolished station")
	expect(Stock.slots({"sword":2,"berry":99,"ale":1,"ale@1":1}) == 5, "15 stack limits and grades")

func _jobs() -> void:
	fresh(2)
	s.bag = {"wood":9, "stone":6, "ore":10}
	expect(craft.place_block(s,CONSTRUCTION,"furnace"), "furnace placed")
	expect(Works.make(s,"iron",1,false,1,CONSTRUCTION), "04 accepted")
	expect(not Works.make(s,"iron",1,false,2,CONSTRUCTION), "queued order occupies station")
	expect(not craft.place_block(s,CONSTRUCTION,"remove"), "10 active station protected")
	s.bag["iron"] = 99
	fill(s.bag)
	s.pos = Vector2.ZERO
	craft.tick(s,4.0)
	reload_slot()
	expect(s.craft.jobs[CONSTRUCTION].seconds == 6.0 and s.count("ore") == 8, "06 preserve timer and debit")
	craft.tick(s,6.0)
	expect(s.craft.finished == 1 and xp == 5, "04 complete despite full pack")
	reload_slot()
	expect(not Works.collect(s,CONSTRUCTION,false), "must return to job")
	s.pos = Vector2(CONSTRUCTION) + Vector2.DOWN
	expect(not Works.collect(s,CONSTRUCTION,false) and s.craft.jobs[CONSTRUCTION].output.iron == 2, "04 holds while full")
	s.bag["iron"] = 98
	expect(Works.collect(s,CONSTRUCTION,false) and s.craft.jobs[CONSTRUCTION].output.iron == 1 and s.count("iron") == 99, "05 claim partial")
	reload_slot()
	craft.tick(s,300.0)
	expect(not Works.collect(s,CONSTRUCTION,false) and xp == 5, "05 claim retry, no extra XP")
	s.bag.erase("spacer0")
	expect(Works.collect(s,CONSTRUCTION,false) and s.count("iron") == 100 and s.craft.jobs.is_empty(), "06 claim rest")
	reload_slot()
	expect(not Works.collect(s,CONSTRUCTION,false) and s.craft.finished == 1 and s.craft.collected == 2, "06 no repeat claim")
	var prior := s.bag.duplicate()
	expect(Works.make(s,"iron",1,false,2), "14 start order")
	craft.tick(s,5.0)
	expect(Works.collect(s,CONSTRUCTION,true) and prior == s.bag and xp == 5, "14 cancel refunds before finish")
	expect(Works.make(s,"iron",1,false,3), "14 start obsolete job")
	s.craft.jobs[CONSTRUCTION].version = -1
	craft.tick(s,999.0)
	expect(Works.collect(s,CONSTRUCTION,true) and prior == s.bag, "14 obsolete version refunds")
	s.award_fn = func(_state: State, _skill: String, value: int) -> void:
		xp += value
		craft.tick(s,0.1)
	expect(Works.make(s,"iron",1,false,4), "12 reentrant test")
	craft.tick(s,20.0)
	expect(xp == 10 and s.craft.finished == 2 and s.craft.jobs[CONSTRUCTION].done, "12 callback cannot repeat production")

func _house() -> void:
	fresh(3)
	s.bag = {"wood":85,"stone":38,"iron":55,"hide":9}
	var p := CONSTRUCTION
	expect(not craft.place_block(s,Vector2i.ZERO,"wall"), "protected site")
	expect(not craft.place_block(s,Vector2i(s.pos),"wall"), "occupied site")
	expect(not craft.place_block(s,p,"roof"), "unsupported")
	var prior := s.bag.duplicate()
	for id: String in ["floor","wall","iron_beam","roof"]:
		expect(craft.can_place(s,p,id).is_empty() and craft.place_block(s,p,id), "layer " + id)
	expect(craft.solid(s,p) and s.blocks[p].size() == 4, "four layers, one collision")
	expect(craft.place_block(s,p+Vector2i.RIGHT,"roof"), "adjacent roof span")
	expect(not craft.place_block(s,p,"remove"), "refuse collapse")
	expect(Build.capture(s), "save blueprint")
	reload_slot()
	craft.rotate(s)
	expect(craft.place_block(s,p+Vector2i(2,1),"blueprint"), "paste rotated blueprint")
	expect(craft.undo(s), "undo compound placement")
	for i: int in 5:
		expect(craft.undo(s), "undo stack")
	expect(s.blocks.is_empty() and s.bag == prior, "refund equals debit")
	s.modifiers.build = 0.5
	expect(craft.place_block(s,p,"door") and not craft.solid(s,p), "walkable door")
	s.modifiers.build = 0.0
	expect(craft.place_block(s,p,"remove") and prior == s.bag, "refund retains discounted price")
	s.tile_fn = func(q: Vector2i) -> Dictionary:
		return {"ground":"water" if q.x > p.x else "grass","solid":q.x > p.x}
	expect(not craft.place_block(s,p+Vector2i.RIGHT*2,"bridge"), "no floating bridge")
	expect(craft.place_block(s,p+Vector2i.RIGHT,"bridge") and craft.place_block(s,p+Vector2i.RIGHT*2,"bridge"), "extend bridge")
	expect(not craft.place_block(s,p+Vector2i.RIGHT,"remove"), "protect bridge support")
	s.pos = Vector2(43,10)
	expect(not craft.place_block(s,Vector2i(43,9),"wall"), "no unclaimed building")
	s.tile_fn = func(_q: Vector2i) -> Dictionary: return {"ground":"grass","solid":false}
	s.block_fn = Callable()
	expect(craft.place_block(s,Vector2i(43,9),"campfire"), "campfire in wild")
	expect(craft.place_block(s,Vector2i(42,9),"flag"), "settlement in wild")
	expect(craft.place_block(s,Vector2i(44,9),"bed"), "settlement building")
	expect(not craft.place_block(s,Vector2i(42,9),"remove"), "flag permanence")
	expect(not craft.place_block(s,Vector2i(44,10),"flag"), "spacing")

func _garden() -> void:
	fresh(4)
	s.bag["iron"] = 3
	var p := CONSTRUCTION
	expect(craft.place_block(s,p,"garden"), "prepare plot")
	craft.act(s,"plant:-6:7")
	expect(not craft.place_block(s,p,"remove"),"protect live crop")
	s.day += 1
	craft.day(s)
	expect(s.craft.plots[p].stage == 1, "dry crop waits")
	craft.act(s,"water:-6:7")
	reload_slot()
	s.mode = "dungeon"
	s.day += 1
	craft.day(s)
	s.mode = "field"
	var before := s.count("carrot")
	craft.act(s,"harvest:-6:7")
	craft.act(s,"harvest:-6:7")
	expect(s.count("carrot") == before + 3 and s.count("seed") == 3 and xp == 12, "spring growth, harvest once")
	expect(craft.place_block(s,p+Vector2i.RIGHT,"coop"),"coop")
	craft.act(s,"feed:-5:7")
	var name: String = s.craft.hens[p+Vector2i.RIGHT].name
	reload_slot()
	s.day += 1
	craft.day(s)
	craft.day(s)
	craft.act(s,"eggs:-5:7")
	expect(s.count("egg") == 1 and name == s.craft.hens[p+Vector2i.RIGHT].name, "hen retained")
	s.weather = "rain"
	s.day = 8
	craft.act(s,"plant:-6:7")
	craft.day(s)
	before = s.count("carrot")
	craft.act(s,"harvest:-6:7")
	expect(s.count("carrot") == before + 2, "rain and seasonal yield")
	craft.rest(s)
	expect(craft.bonus(s,"xp") > 0.0 and s.craft.buffs.size() == 1, "rest bonus")

func _meals() -> void:
	fresh(5)
	s.bag = {"berry":3,"ale@2":1,"crystal":1,"essence":1,"stew@1":1,"fish_pie":1,"trail_mix":1}
	s.mode = "room"
	s.chapter = 3
	s.place = "tavern"
	s.pos = Vector2(-5,-2)
	world.configure(s)
	expect(Works.make(s,"ember_cordial",1,false,1),"preserve ale quality")
	reload_slot()
	craft.tick(s,24.0)
	expect(Works.collect(s, Works.BAR, false) and s.count("ember_cordial@2") == 1,"second brew")
	s.hp = 5.0
	expect(Works.eat(s,"stew@1",false) and s.hp == 53.0, "Silver meal")
	expect(not Works.eat(s,"fish_pie",false) and s.count("fish_pie") == 1,"replacement denied")
	expect(Works.eat(s,"fish_pie",true) and s.count("fish_pie") == 0, "replace")
	expect(Works.eat(s,"trail_mix",false) and Works.eat(s,"ember_cordial@2",false), "other roles")
	reload_slot()
	expect(s.craft.buffs.size() == 3 and craft.bonus(s,"armor") == 3.0,"3 buffs, identity")
	craft.tick(s,360.0)
	expect(s.craft.buffs.is_empty() and craft.bonus(s,"damage") == 0.0, "expire all")

func _automation() -> void:
	fresh(6)
	s.bag = {"wood":55,"iron":2,"stone":9,"ore":2}
	var base := CONSTRUCTION + Vector2i.LEFT*2
	var dst := base + Vector2i.RIGHT*4
	var line := ["chest","hopper","furnace","hopper","chest"]
	for i: int in range(5):
		expect(craft.place_block(s, base+Vector2i.RIGHT*i,line[i]),"auto " + line[i])
	s.pos = Vector2(base) + Vector2.DOWN
	expect(Home.transfer(s,base,true,"ore",2),"load ore")
	craft.tick(s,1.0)
	expect(s.craft.jobs.is_empty(),"no free fuel")
	expect(Home.transfer(s,base,true,"wood",1),"load fuel")
	fill(s.craft.chests[dst], Stock.CHEST)
	craft.tick(s,1.0)
	expect(s.craft.jobs.has(CONSTRUCTION) and s.craft.chests[base].is_empty(),"debit once")
	reload_slot()
	craft.tick(s,10.0)
	expect(s.craft.jobs[CONSTRUCTION].done and xp == 5, "full chest blocked")
	s.craft.chests[dst].erase("spacer0")
	craft.tick(s,1.0)
	expect(s.craft.jobs.is_empty() and s.craft.chests[dst].iron == 2 and xp == 5, "output delivered once")
	s.pos = Vector2(dst) + Vector2.DOWN
	expect(not craft.place_block(s,dst,"remove"), "protect stocked chest")
	expect(Home.transfer(s,dst,false,"iron",2) and s.count("iron") == 2,"take iron")

func _menus() -> void:
	fresh()
	var pages: Array[String] = ["bag","chest","build","recipes","jobs","flag","capture"]
	var seen: Dictionary = {}
	while not pages.is_empty():
		var id: String = pages.pop_front()
		if seen.has(id):
			continue
		seen[id] = true
		var page := craft.panel(s,id)
		expect(page.has("rows") and not page.rows.is_empty(), "empty menu " + id)
		for row: Dictionary in page.rows:
			if row.id.begins_with("page:"):
				pages.append(row.id.trim_prefix("page:"))
	var order: String = craft.panel(s,"recipe:trail_mix").rows[0].id
	expect(craft.act(s, order) == "back" and s.count("trail_mix") == 1, "UI cook")
	expect(craft.act(s, order) == "" and s.count("trail_mix") == 1, "UI stale order")
	expect(craft.act(s, craft.panel(s,"eat:trail_mix").rows[0].id) == "back", "UI eat")

func _smithy() -> void:
	fresh(7)
	s.bag = {"sword":1,"dagger":1,"wood":30,"stone":20,"herb":20,"hide":6,"essence":4,"iron":25,"crystal":20,"ore":5,"stew":2}
	var p := CONSTRUCTION
	for i: int in range(4):
		var kind: String = ["anvil","loom","arcane","table"][i]
		var cell: Vector2i = p + Build.DIRS[i] if i != 1 else p
		expect(craft.place_block(s,cell,kind),"smithy " + kind)
		var detail := craft.panel(s,"at:%d:%d" % [cell.x,cell.y])
		expect(not detail.rows.is_empty(),"station " + kind)
	for name: String in ["cloth","leather","sword_oil","rune"]:
		var make: String = craft.panel(s,"recipe:" + name).rows[0].id
		expect(craft.act(s,make) == "back" and s.count(name) > 0, "produce " + name)
	var temper: String = craft.panel(s,"recipes:anvil").rows.back().id
	craft.act(s,temper)
	craft.act(s,temper)
	expect(craft.bonus(s,"damage") == 1.0 and s.count("leather") == 0, "temper cap and duplicate")
	var cmd: String = craft.panel(s,"recipes:arcane").rows[1].id
	craft.act(s,cmd)
	expect(craft.bonus(s,"armor") == 2.0 and s.count("rune") == 0, "ward rune")
	reload_slot()
	s.weapon = "dagger"
	expect(craft.bonus(s,"armor") == 0.0 and craft.bonus(s,"damage") == 0.0,"pattern attaches to style")
	craft.act(s,"oil")
	expect(craft.bonus(s,"damage") == 3.0, "oil bonus")
	s.companion = "marcus"
	var table: String = craft.panel(s,"at:-6:6").rows[0].id
	craft.act(s,table)
	craft.act(s,table)
	expect(s.count("stew") == 1 and craft.bonus(s,"damage") == 5.0, "supper once per day")
	reload_slot()
	craft.tick(s,240.0)
	expect(craft.bonus(s,"damage") == 0.0,"oil and supper expire")
	s.weapon = "sword"
	expect(craft.bonus(s,"armor") == 2.0 and craft.bonus(s,"damage") == 1.0,"smithing persists")

func _smithing_choices() -> void:
	fresh(8)
	s.bag = {"sword":1, "dagger":1, "iron":12, "leather":6, "stone":4}
	expect(craft.place_block(s,CONSTRUCTION,"anvil"), "choice anvil")
	# Locked until the first pattern, and failed commands never spend supplies.
	var before := s.bag.duplicate()
	craft.act(s,"specialize:sword:%d:force" % s.craft.serial)
	expect(s.bag == before and craft.bonus(s,"power") == 0.0, "specialization requires pattern")
	var temper: String = craft.panel(s,"recipes:anvil").rows.back().id
	craft.act(s,temper)
	var token: int = s.craft.serial
	s.pos = Vector2(500,500)
	before = s.bag.duplicate()
	craft.act(s,"specialize:sword:%d:force" % token)
	expect(s.bag == before and craft.bonus(s,"power") == 0.0, "remote anvil rejected")
	s.pos = Vector2(CONSTRUCTION) + Vector2.DOWN
	craft.act(s,"specialize:sword:%d:force" % token)
	expect(is_equal_approx(craft.bonus(s,"power"),0.15), "force improves power")
	expect(s.count("iron") == 7 and s.count("leather") == 4, "force pays exact bill")
	s.mod_fn = craft.bonus
	expect(is_equal_approx(ArsenalCatalog.damage(s), 16.1), "force damage reaches combat calculation")
	var force_field := FieldCombat.new()
	force_field.start(s)
	var gear_rows: Array = force_field.panel(s,"gear").rows
	var sword_description := ""
	for row: Dictionary in gear_rows:
		if row.id == "equip:sword":
			sword_description = row.detail
	expect("6.0 stamina" in sword_description and "Force" in sword_description, "gear shows actual force cost and choice")
	s.stamina = 100.0
	force_field._begin(s,Vector2.RIGHT)
	expect(is_equal_approx(s.stamina,94.0), "force increases attack stamina")
	before = s.bag.duplicate()
	craft.act(s,"specialize:sword:%d:efficient" % token)
	expect(s.bag == before and is_equal_approx(craft.bonus(s,"power"),0.15), "stale choice rejected")
	reload_slot()
	expect(is_equal_approx(craft.bonus(s,"power"),0.15), "choice survives reload")
	s.weapon = "dagger"
	expect(craft.bonus(s,"power") == 0.0, "choice belongs to weapon style")
	s.weapon = "sword"
	craft.act(s,"specialize:sword:%d:efficient" % s.craft.serial)
	expect(is_equal_approx(craft.bonus(s,"power"),-0.10), "choice replacement changes power")
	before = s.bag.duplicate()
	craft.act(s,"specialize:sword:%d:efficient" % s.craft.serial)
	expect(s.bag == before, "reselect does not charge")
	reload_slot()
	expect(is_equal_approx(craft.bonus(s,"power"),-0.10), "replacement survives reload")
	s.mod_fn = craft.bonus
	expect(is_equal_approx(ArsenalCatalog.damage(s), 12.6), "actual damage applies pattern and temper")
	var field := FieldCombat.new()
	field.start(s)
	s.stamina = 100.0
	field._begin(s,Vector2.RIGHT)
	expect(is_equal_approx(s.stamina,96.25), "field attacks apply efficient cost")
	s.arena = {"grounded":true, "facing":1, "moving":false, "stamina_delay":0.0}
	s.stamina = 100.0
	ArenaFighter._attack(s,false,false)
	expect(is_equal_approx(s.stamina,96.25), "arena attacks apply efficient cost")
	s.bag.erase("iron")
	before = s.bag.duplicate()
	craft.act(s,"specialize:sword:%d:force" % s.craft.serial)
	expect(s.bag == before and is_equal_approx(craft.bonus(s,"power"),-0.10), "cannot replace without full cost")
	s.craft.specialties = "unrecognized"
	s.bag.iron = 5
	before = s.bag.duplicate()
	craft.act(s,"specialize:sword:%d:force" % s.craft.serial)
	expect(s.bag == before and s.craft.specialties == "unrecognized", "unknown saved specialization data remains intact")

func _pipeline() -> void:
	var chest := Vector2i(-8,7)
	var sink := Vector2i(-3,7)
	var furnace := Vector2i(-5,7)
	for fps: int in [30,60,120]:
		fresh()
		s.bag = {"wood":65,"stone":20,"iron":20,"ore":6}
		var line := ["chest","hopper","hopper","furnace","hopper","chest"]
		for i: int in line.size():
			expect(craft.place_block(s,chest+Vector2i.RIGHT*i,line[i]),"line piece")
		s.pos = Vector2(chest) + Vector2.DOWN
		expect(Home.transfer(s,chest,true,"ore",6),"store ore")
		expect(Home.transfer(s,chest,true,"wood",3),"store fuel")
		var turn := Vector2i(-6,7)
		s.craft.rot[turn] = 2
		craft.tick(s,1.0)
		expect(s.craft.jobs.is_empty() and s.craft.chests[chest].ore == 6,"cycle stalls")
		expect(craft.place_block(s,turn,"remove"),"remove segment")
		craft.tick(s,1.0)
		expect(s.craft.jobs.is_empty() and s.craft.chests[chest].wood == 3,"disconnected line")
		expect(craft.place_block(s,turn,"hopper"),"replace segment")
		for frame: int in 11 * fps:
			craft.tick(s,1.0 / float(fps))
		expect(s.craft.chests[sink].get("iron",0) == 2 and xp == 5,"first transfer at %d FPS" % fps)
		expect(s.craft.jobs.is_empty() and s.craft.chests[chest].ore == 4, "whole batch once")
		craft.tick(s,22.0)
		expect(s.craft.chests[sink].get("iron",0) == 6 and xp == 15,"22s fast forward")
		expect(not s.craft.jobs.has(furnace) and s.craft.chests[chest].is_empty(),"line idle, no lost goods")

func _conditions() -> void:
	fresh()
	var p := CONSTRUCTION
	s.bag["wood"] = 50
	s.pos = Vector2(p)
	for d: Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT]:
		expect(craft.place_block(s,p+d,"wall"), "build room")
	expect(not craft.place_block(s,p+Vector2i.DOWN,"wall"),"preserve last exit")
	expect(craft.place_block(s,p+Vector2i.DOWN,"door"),"door maintains access")
	fresh()
	s.battle.mobs = [{"hp":1.0,"p":Vector2(p)}]
	expect(not craft.place_block(s,p,"wall"),"enemy occupancy")
	s.battle.mobs.clear()
	s.pos = Vector2(p) + Vector2(0.7,0.7)
	expect(not craft.place_block(s,p,"wall"),"player corner collision")
	s.pos = Vector2(p) + Vector2.DOWN
	s.bag = {"wood":50,"iron":5}
	s.tile_fn = func(_point: Vector2i) -> Dictionary: return {"ground":"grass","solid":false}
	s.block_fn = Callable()
	expect(craft.place_block(s,p,"wall"),"support post")
	for step: int in 4:
		expect(craft.place_block(s,p+Vector2i.RIGHT*step,"roof"), "standard span")
	expect(not craft.place_block(s,p+Vector2i.RIGHT*4,"roof"),"span limit")
	for step: int in range(3,-1,-1):
		expect(craft.place_block(s,p+Vector2i.RIGHT*step,"remove"),"remove roof")
	expect(craft.place_block(s,p,"iron_beam"), "reinforce")
	for step: int in 8:
		s.pos = Vector2(p + Vector2i.RIGHT*step) + Vector2.DOWN
		expect(craft.place_block(s,p+Vector2i.RIGHT*step,"roof"),"reinforced span")
	expect(not craft.place_block(s,p+Vector2i.RIGHT*8,"roof"), "reinforced limit")

func _data() -> void:
	fresh()
	s.chapter = 7
	for id: String in Book.RECIPES:
		var rec: Dictionary = Book.RECIPES[id]
		var key: String = rec.station
		expect(Book.STATIONS.has(key) and (key == "hand" or Book.BLOCKS.has(key)), "known station " + id)
		expect(not Stock.bill(rec.cost, 1).is_empty(), "positive bill " + id)
		if Book.MEALS.has(id):
			expect(Works.meal_info(id).left > 0.0,"meal duration")
	# Check ingredient reachability from world, crops and livestock alone.
	var supply := {}
	for source: String in ["wood","herb","berry","stone","ore","meat","hide","crystal","seed","essence","fish","carrot","egg"]:
		supply[source] = true
	var possible := {"hand":true}
	for iteration: int in Book.RECIPES.size() + Book.BLOCKS.size():
		for station: String in Book.BLOCKS:
			if supply.has_all(Build.cost(s,station).keys()):
				possible[station] = true
		for id: String in Book.RECIPES:
			var recipe: Dictionary = Book.RECIPES[id]
			if not id in supply and possible.has(recipe.station) and supply.has_all(Stock.bill(recipe.cost,1).keys()):
				supply[id] = true
	expect(supply.has_all(Book.RECIPES.keys()) and possible.has_all(Book.BLOCKS.keys()),"acyclic production paths")

func _seasonal() -> void:
	fresh(8)
	var p := CONSTRUCTION
	expect(craft.place_block(s,p,"garden"), "seasonal plot")
	s.day = 7
	craft.day(s)
	var berries := s.count("berry")
	craft.act(s,"hedge:-6:7")
	craft.act(s,"water:-6:7")
	s.day += 1
	craft.day(s)
	expect(s.craft.plots[p].stage == 1 and s.craft.plots[p].growth == 1,"two-day crop halfway")
	reload_slot()
	s.day += 1
	craft.day(s)
	expect(s.craft.plots[p].growth == 1,"dry summer")
	s.weather = "rain"
	s.day += 1
	craft.day(s)
	expect(s.craft.plots[p].stage == 2,"rain ripens rosehips")
	craft.act(s,"harvest:-6:7")
	expect(s.count("berry") == berries + 5,"summer bonus")
	s.day = 16
	var herbs := s.count("herb")
	craft.act(s,"herbs:-6:7")
	craft.day(s)
	craft.act(s,"harvest:-6:7")
	expect(s.count("herb") == herbs + 3, "autumn bonus")
	s.bag["hide"] = 2
	s.bag["wood"] = 50
	var bed := p + Vector2i.RIGHT
	expect(craft.place_block(s,bed,"bed"), "bed near garden")
	for dir: Vector2i in Build.DIRS:
		var tile := bed + dir
		if tile == p:
			continue
		expect(craft.place_block(s,tile,"wall"), "bed walls")
	for dir: Vector2i in Build.DIRS:
		if dir == Vector2i.RIGHT:
			continue
		expect(craft.place_block(s,p+dir,"door" if dir == Vector2i.DOWN else "wall"), "garden walls")
	var open_score := Home.hearth(s)
	for tile: Vector2i in [p+Vector2i.UP,p,bed]:
		expect(craft.place_block(s,tile,"roof"), "build greenhouse roof")
	expect(Home.enclosed(s,bed) and Home.hearth(s) == open_score + 3,"closed hearth")
	s.day = 22
	craft.day(s)
	craft.act(s,"herbs:-6:7")
	s.day += 1
	craft.day(s)
	expect(s.craft.plots[p].stage == 1,"indoor plants out of rain")
	craft.act(s,"water:-6:7")
	s.day += 1
	craft.day(s)
	expect(s.craft.plots[p].amount == 3, "winter shelter bonus")
	expect(craft.place_block(s,bed,"remove") and not Home.enclosed(s,bed), "open hearth")
	craft.rest(s)
	reload_slot()
	expect(craft.bonus(s,"xp") == open_score * 0.01,"saved sanctuary effect")

func _more_meals() -> void:
	fresh()
	s.mode = "room"
	s.place = "home"
	s.pos = Vector2(4,-2)
	world.configure(s)
	var cooking: Array = craft.panel(s,"recipes:stove").rows
	expect(cooking.any(func(row: Dictionary) -> bool: return row.id == "go:kitchen:table"),"tasting table reachable")
	for id: String in ["root_glaze","fern_roll","fire_ribs","tide_chowder","dune_cake","dusk_fillet","sunrise_roast"]:
		expect(not Book.RECIPES.has(id) and Book.MEALS.has(id), "regional dish " + id)
		var item := id + "@3"
		expect(s.trade({}, {item:1}) and craft.act(s, "eat:"+item) == "back", "regional consumption " + id)
		expect(s.craft.buffs[Book.MEALS[id][1]].item == item and s.count(item) == 0,"regional buff " + id)
	for id: String in Stock.WEAPONS:
		expect(Stock.limit(id) == 1 and Craft.Arms.WEAPONS.has(id) and Book.RECIPES.has(id), "weapon roster " + id)
		if int(Book.RECIPES[id].get("chapter",1)) > 1:
			expect(not Works.make(s,id,1,false,1), "locked recipe " + id)
	var prior := s.bag.duplicate()
	craft.act(s,"make:trail_mix:1.5:0:1")
	expect(prior == s.bag, "reject malformed order")
