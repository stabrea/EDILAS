extends RefCounted

const State = preload("res://core/state.gd")
const Food = preload("res://craft/perishables.gd")
const Book = preload("res://craft/book.gd")
const Stock = preload("res://craft/stock.gd")
const Gear = preload("res://craft/gear.gd")
const Build = preload("res://craft/building.gd")
const Nutrition = preload("res://journey/nutrition.gd")
const TOWN_FURNACE := Vector2i(7, -1)
const BAR := "tavern:brew"
const READY_EPSILON := 0.00001

const PUBLIC := {"campfire":Vector2i(-1,4),"workbench":Vector2i(-4,4)}

static func nearby(s: State, p: Vector2i, reach: float = 2.1) -> bool:
	if s.mode != "field" or s.pos.distance_to(Vector2(p)) > reach:
		return false
	if s.blocks.is_empty():return true
	# Sharing a work surface across a counter is intentional. A closed
	# wall between the pilgrim and the work surface blocks access.
	var origin := Vector2i(s.pos.round())
	for i:int in range(1,10):
		var cell:=Vector2i(s.pos.lerp(Vector2(p),i*.1).round())
		if cell!=origin and cell!=p and "wall" in s.blocks.get(cell,[]):
			return false
	return true

# A queue is tied to a physical station, never to a recipe tab. Field jobs
# continue when we leave. Room positions never alias overworld coordinates.
static func station_key(s: State, kind: String, requested: Variant = null) -> Variant:
	if kind == "hand":
		return "hand"
	if not s.near(kind):
		return null
	if s.mode == "room":
		if requested is Vector2i:
			return null
		return s.place + ":" + kind
	if s.mode != "field":
		return null
	if requested is Vector2i:
		if kind == "furnace" and requested == TOWN_FURNACE and nearby(s,TOWN_FURNACE,2.4):
			return TOWN_FURNACE
		if nearby(s, requested) and kind in s.blocks.get(requested, []):
			return requested
		return null
	var closest: Variant = null
	var distance := 2.11
	if kind == "furnace" and nearby(s,TOWN_FURNACE,2.4):
		distance = s.pos.distance_to(Vector2(TOWN_FURNACE))
		closest = TOWN_FURNACE
	var center := Vector2i(s.pos.round())
	for x: int in range(-2, 3):
		for y: int in range(-2, 3):
			var cell := center + Vector2i(x, y)
			if kind in s.blocks.get(cell, []) and nearby(s, cell):
				var d := s.pos.distance_to(Vector2(cell))
				if d < distance:
					distance = d
					closest = cell
	if closest != null:
		return closest
	# Only the public workbench and campfire use immediate field recipes.
	return kind if PUBLIC.has(kind) and nearby(s,PUBLIC[kind],2.4) else null

static func _prepare(s: State, id: String, batch: Variant, season: bool, requested: Variant) -> Dictionary:
	if not Book.RECIPES.has(id) or not Stock.valid_amount(batch) or batch > 99:
		return {"error":"Select a recipe and a batch of 1 to 99."}
	var recipe: Dictionary = Book.RECIPES[id]
	if s.chapter < int(recipe.get("chapter", 1)):
		return {"error":"Reach chapter %d first." % recipe.chapter}
	var meal := Book.MEALS.has(id)
	if season and (not meal or recipe.station != "stove"):
		return {"error":"Only dishes from the stove can be seasoned."}
	var key: Variant = station_key(s, recipe.station, requested)
	if key == null:
		return {"error":"Stand near a %s." % str(Book.STATIONS[recipe.station]).to_lower()}
	var seconds := int(recipe.get("time", 0)) * int(batch)
	if seconds > 0 and s.craft.jobs.has(key):
		return {"error":"Finish and collect the previous batch first."}
	var rows: Array = recipe.cost.duplicate(true)
	if season:
		rows.append(["herb", 1])
	var cost := Stock.bill(rows, batch)
	if cost.is_empty():
		return {"error":"Invalid ingredients."}
	var tier := 0
	# Use plain ale first. Higher grades preserve their contribution through
	# the second brewing step, in ascending order. Do not strip item identity.
	if cost.has("ale"):
		var required := int(cost.ale)
		var score := 0
		for quality: int in range(5):
			var name := "ale" if quality == 0 else "ale@%d" % quality
			var used := mini(required, s.count(name))
			if used > 0:
				cost[name] = used
				required -= used
				score += quality * used
			elif quality == 0:
				cost.erase("ale")
		if required > 0:
			return {"error":"Brew %d more ale." % required}
		tier = floori(float(score) / float(batch))
	var output := id
	if meal:
		tier += 1 if season else 0
		var mastery := int(s.craft.mastery.get(id, 0))
		tier += int(mastery >= 5) + int(mastery >= 15)
		var roll := absi(hash([s.seed_value, id, mastery])) % 1000
		if roll < int(clampf(s.mod("quality"), 0.0, 0.5) * 1000.0):
			tier += 1
		if tier > 0:
			output += "@%d" % mini(tier, 4)
	var gain := {output:int(recipe.get("count", 1)) * int(batch)}
	var issue := Stock.change(s.bag, cost, gain if seconds == 0 else {}, Stock.CAPACITY, false)
	return {"error":issue, "station":recipe.station, "id":id, "key":key, "inputs":cost,
		"output":gain, "seconds":seconds, "batch":batch, "version":1, "done":false}

static func _record(s: State, job: Dictionary) -> void:
	var id: String = job.id
	var meal := Book.MEALS.has(id)
	if job.done:
		# Cooking transforms the ingredients. Finished drinks age at the station.
		job.erase("food_lots")
		Food.credit(job,Food.receipt(s.day,{},job.output))
	s.craft.mastery[id] = int(s.craft.mastery.get(id, 0)) + int(job.batch)
	s.craft.finished += 1
	# Several identical orders can finish in a single overnight jump.
	var cue := "pour" if job.station == "brew" else ("cook" if meal else "craft")
	if not job.done or cue not in s.sounds:
		s.sound(cue)
	s.award("cooking" if meal else "crafting", 5 * int(job.batch))

# Accepted requests are numbered. Repeated frame input cannot spend twice.
static func make(s: State, id: String, batch: Variant, season: bool, token: int, requested: Variant = null) -> bool:
	if token != int(s.craft.serial):
		s.notify("That order has already changed.")
		return false
	var job := _prepare(s, id, batch, season, requested)
	if job.error != "":
		s.notify(job.error)
		return false
	var queued := int(job.seconds) > 0
	if queued:
		Food.credit(job,Food.receipt(s.day,s.flags,job.inputs))
	if not s.trade(job.inputs, {} if queued else job.output):
		s.notify("Check ingredients and pack space.")
		return false
	s.craft.serial += 1
	if queued:
		s.craft.jobs[job.key] = job
		s.sound("craft")
		s.notify("Started %s  ·  %ds. Travel and sleep count." % [Stock.list(job.output), job.seconds])
	else:
		s.craft.collected += int(job.output.values()[0])
		_record(s, job)
		s.notify("Made " + Stock.list(job.output))
	return true

static func collect(s: State, key: Variant, cancel: bool) -> bool:
	if not s.craft.jobs.has(key):
		s.notify("Nothing waiting.")
		return false
	var job: Dictionary = s.craft.jobs[key]
	if key != station_key(s, job.station, key):
		s.notify("Return to the original station.")
		return false
	if cancel:
		if job.done:
			s.notify("Already finished. Collect the result.")
			return false
		# Keep failed refunds atomic, even when an ingredient expired mid-order.
		var refund := job.duplicate(true)
		var totals := {"risk":0,"lost":0}
		Food.expire(s.day,refund,refund.inputs,totals)
		if not Stock.trade(s,{},refund.inputs,0,Food.receipt(s.day,refund,refund.inputs)):
			s.notify("Make room for all the ingredients first.")
			return false
		s.craft.jobs.erase(key)
		s.notify("Batch canceled. All ingredients returned." if totals.lost==0 else "Batch canceled. %d spoiled during brewing."%totals.lost)
		return true
	if not job.done:
		s.notify("Still working. Leave menus to resume time.")
		return false
	var item: String = job.output.keys()[0]
	var amount := mini(int(job.output[item]), Stock.room(s.bag, item, Stock.CAPACITY))
	if amount <= 0:
		s.notify("Pack full. Your batch stays here.")
		return false
	var registry: Variant = Gear.plan_trade(s, {}, {item:amount})
	if registry == null or not Stock.move(job.output, s.bag, item, amount, Stock.CAPACITY):
		s.notify("Could not collect the batch. It stays here.")
		return false
	if not registry.is_empty():
		s.craft.gear = registry
	Food.credit(s.flags,Food.receipt(s.day,job,{item:amount}))
	Food.debit(job,{item:amount})
	s.craft.collected += amount
	if job.output.is_empty():
		s.craft.jobs.erase(key)
	s.sound("loot")
	s.notify("Collected %d %s. %d left." % [amount, Stock.title(item), int(job.output.get(item, 0))])
	return true

static func tick(s: State, dt: float) -> void:
	if dt <= 0.0 or not is_finite(dt):
		return
	if s.craft.buffs.is_empty() and s.craft.jobs.is_empty() and s.craft.hoppers.is_empty():
		return
	if s.craft.hoppers.is_empty():
		_advance_orders(s, dt)
		return
	# Split at whole automation seconds. At 30, 60 and 120 FPS a batch
	# starts on the same pulse and spends exactly its declared time inside.
	var remaining := dt
	while remaining > 0.000000001:
		var step := minf(remaining, 1.0 - float(s.craft.pulse))
		remaining -= step
		s.craft.pulse += step
		var due: bool = s.craft.pulse >= 0.999999999
		if due:
			s.craft.pulse = 0.0
		_advance_orders(s, step)
		if not due:
			continue
		var changed := _automate(s)
		if not changed and remaining >= 1.0:
			# A stable line cannot move again until an order finishes.
			# Skip only whole idle pulses. Keep the next handoff and any
			# fractional pulse on the same clock as real-time production.
			var idle := floorf(remaining)
			for job: Dictionary in s.craft.jobs.values():
				if not job.done:
					idle = minf(idle, floorf(float(job.seconds) - READY_EPSILON))
			if idle > 0.0:
				_advance_orders(s, idle)
				remaining -= idle

# Resolve simultaneous orders in station order. For longer steps, advance
# to each completion first so awards see the buffs active at that instant.
static func _advance_orders(s: State, dt: float) -> void:
	var remaining := dt
	while remaining > 0.0:
		var step := remaining
		if not s.craft.buffs.is_empty() or s.craft.jobs.size() > 1:
			for key: Variant in s.craft.jobs:
				var job: Dictionary = s.craft.jobs[key]
				if not job.done and job.seconds > READY_EPSILON and job.version == 1 and Book.RECIPES.has(job.id):
					step = minf(step, float(job.seconds))
		_tick_segment(s, step)
		remaining -= step

static func _tick_segment(s: State, dt: float) -> void:
	for role: String in s.craft.buffs.keys():
		var food: Dictionary = s.craft.buffs[role]
		food.left -= dt
		if food.left <= 0.0:
			s.craft.buffs.erase(role)
	for key: Variant in s.craft.jobs.keys():
		var job: Dictionary = s.craft.jobs[key]
		if job.done:
			continue
		# Frozen production payloads survive balancing edits. If the recipe
		# itself is retired, the player can reclaim the original ingredients.
		if job.version != 1 or not Book.RECIPES.has(job.id):
			continue
		job.seconds = maxf(0.0, float(job.seconds) - dt)
		if job.seconds <= READY_EPSILON:
			job.done = true
			_record(s, job)
			var notice := "%s ready at the %s." % [Stock.list(job.output), str(Book.STATIONS[job.station]).to_lower()]
			if notice not in s.messages:
				s.notify(notice)

# Hoppers double as pipe segments. A broken link, loop, or eleventh segment
# leaves stock in its current owner. Direction is part of the saved layout.
static func route(s: State, p: Vector2i) -> Dictionary:
	var seen: Dictionary = {}
	var at := p
	while s.craft.hoppers.has(at):
		if seen.has(at):
			return {"error":"Loop in the line. Turn a hopper."}
		if seen.size() >= 10:
			return {"error":"Line too long. Use up to 10 hoppers."}
		seen[at] = true
		at += Build.DIRS[int(s.craft.rot[at])]
	if not s.craft.chests.has(at) and "furnace" not in s.blocks.get(at, []):
		return {"error":"No receiving chest or furnace."}
	return {"error":"", "dest":at, "count":seen.size()}

# Only chest -> furnace or furnace -> chest is legal. A pulse transfers one
# whole batch per directed hopper. Paused clocks cannot create new material.
static func _automate(s: State) -> bool:
	var changed := false
	for p: Vector2i in s.craft.hoppers:
		var dir: Vector2i = Build.DIRS[int(s.craft.rot[p])]
		var src := p - dir
		if not s.craft.chests.has(src) and "furnace" not in s.blocks.get(src, []):
			continue
		var line := route(s,p)
		if not line.error.is_empty():
			continue
		var dst: Vector2i = line.dest
		if s.craft.chests.has(src) and "furnace" in s.blocks.get(dst, []) and not s.craft.jobs.has(dst):
			var recipe: Dictionary = Book.RECIPES.iron
			var inputs := Stock.bill(recipe.cost, 1)
			if Stock.change(s.craft.chests[src], inputs, {}, Stock.CHEST) == "":
				changed = true
				s.craft.jobs[dst] = {"station":"furnace", "id":"iron", "inputs":inputs,
					"output":{"iron":recipe.count}, "seconds":recipe.time, "version":1,
					"done":false, "batch":1, "key":dst}
		elif s.craft.chests.has(dst) and "furnace" in s.blocks.get(src, []) and s.craft.jobs.has(src):
			var job: Dictionary = s.craft.jobs[src]
			if job.done and job.output.has("iron"):
				if Stock.move(job.output, s.craft.chests[dst], "iron", job.output.iron, Stock.CHEST):
					s.craft.jobs.erase(src)
					changed = true
	return changed

static func describe(values: Dictionary) -> String:
	var phrases := PackedStringArray()
	for key: String in values:
		var value := float(values[key])
		var unit := "%" if key in ["speed", "resistance", "xp"] else ""
		var number := roundi(value * 100.0) if unit != "" else roundi(value)
		phrases.append("%+d%s %s" % [number, unit, "stamina/s" if key == "stamina" else key])
	return ", ".join(phrases)

static func meal_info(item: String) -> Dictionary:
	return Nutrition.meal_info(item)

static func meal_label(item: String) -> String:
	var dish := meal_info(item)
	return "%s · +%d HP, +%d food, +%d stamina · %s for %ds" % [dish.role, dish.hp, Nutrition.nourishment(item), dish.stamina, describe(dish.effects), dish.left]

static func eat(s: State, item: String, confirmed: bool) -> bool:
	if item in ["berry","apple"]:
		if s.count(item)<=0:
			s.notify("No apples left in your pack." if item=="apple" else "No berries left in your pack.")
			return false
		return Nutrition.eat(s,item,confirmed)
	var base := Stock.base(item)
	if s.count(item) <= 0 or (base != "poultice" and not Book.MEALS.has(base)):
		s.notify("That item is no longer in your pack.")
		return false
	if base == "poultice":
		if s.hp >= s.max_hp:
			s.notify("Already at full health.")
			return false
		if not s.trade({item:1}, {}):
			return false
		s.hp = minf(s.max_hp, s.hp + 30.0)
		s.sound("heal")
		s.notify("Bound your wounds.")
		return true
	return Nutrition.eat(s,item,confirmed)

static func bonus(s: State, key: String) -> float:
	if s.craft.is_empty():
		return 0.0
	var result := 0.0
	if key == "resistance" and s.count("waystone") > 0:
		result += 0.10
	var armor: String = s.craft.get("armor", "")
	if s.count(armor) > 0:
		result += float(Book.KIT.get(armor, {}).get(key, 0.0))
	for buff: Dictionary in s.craft.get("buffs", {}).values():
		result += float(buff.effects.get(key, 0.0))
	return minf(result, 0.8) if key == "resistance" else result
