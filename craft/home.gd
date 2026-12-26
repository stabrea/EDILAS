extends RefCounted

const State = preload("res://core/state.gd")
const Food = preload("res://craft/perishables.gd")
const Stock = preload("res://craft/stock.gd")
const Build = preload("res://craft/building.gd")
const Book = preload("res://craft/book.gd")
const Irrigation = preload("res://craft/irrigation.gd")
const Works = preload("res://craft/workshop.gd")
const Smith = preload("res://craft/smithy.gd")
const Gear = preload("res://craft/gear.gd")
const COMFORT := {"table":1, "bed":2, "lantern":1, "campfire":2, "stove":2, "garden":1, "brew":1, "coop":1, "workbench":1}
const HOME_CHEST := "home"
const Southbank = preload("res://world/southbank.gd")
const CROPS := {
	"carrot":["Carrots",1,2,0,"Spring"],
	"berry":["Rosehips",2,4,1,"Summer"],
	"herb":["Herbs",1,2,2,"Autumn"]
}
const SOW := {"plant":"carrot","hedge":"berry","herbs":"herb"}

static func day(s: State) -> void:
	if s.craft.last_day >= s.day:
		return
	s.craft.last_day = s.day
	var rain := s.weather in ["rain", "storm", "drizzle"]
	if rain: s.flags.erase(Irrigation.CAN)
	for p: Vector2i in s.craft.plots:
		var plot: Dictionary = s.craft.plots[p]
		var shower: bool = rain and "roof" not in s.blocks.get(p, [])
		if plot.stage == 1 and (plot.wet or shower):
			var crop: Array = CROPS[plot.get("crop","carrot")]
			plot.growth = int(plot.get("growth",0)) + 1
			if plot.growth >= crop[1]:
				var season := floori((s.day - 1) / 7.0) % 4
				var bonus: bool = season == crop[3] or (season == 3 and "roof" in s.blocks.get(p, []))
				plot.stage = 2
				plot.amount = int(crop[2]) + int(bonus)
		# An existing watering covers this growth step. Only an unused
		# shower can moisten the soil for the next one.
		plot.wet = shower and (plot.stage!=1 or plot.wet)
	for hen: Dictionary in s.craft.hens.values():
		if hen.fed:
			hen.eggs += 1
			hen.fed = false

# Flood the actual room, respecting thresholds as boundaries. A doorway
# gives access while still keeping in warmth. An absent roof vents a room.
static func enclosed(s: State, p: Vector2i) -> bool:
	var frontier: Array[Vector2i] = [p]
	var seen := {p:true}
	var exit_found := false
	while not frontier.is_empty():
		var here: Vector2i = frontier.pop_front()
		var column: Array = s.blocks.get(here,[])
		if "roof" not in column:
			return false
		for dir: Vector2i in Build.DIRS:
			var step := here + dir
			if seen.has(step):
				continue
			seen[step] = true
			var neighbor: Array = s.blocks.get(step,[])
			if "door" in neighbor:
				exit_found = true
			elif "wall" not in neighbor:
				frontier.append(step)
	return exit_found

# Repeated furnishings never stack within the same hearth.
static func hearth(s: State) -> int:
	var center := Vector2i(-5, 0) if s.mode == "room" else Vector2i(s.pos.round())
	var area := Rect2i(center-Vector2i(4,4),Vector2i(9,9))
	if s.mode=="room" and s.place=="home" and s.flags.get("southbank",false)==true:
		# Measure nearby comforts from the actual house exterior.
		area = Southbank.footprint(Southbank.PLOTS.home).grow(4)
	var unique: Dictionary = {}
	var sheltered := false
	for x: int in range(area.position.x,area.end.x):
		for y: int in range(area.position.y,area.end.y):
			var p := Vector2i(x,y)
			for id: String in s.blocks.get(p, []):
				unique[id] = true
				if id == "bed" and s.mode == "field" and Works.nearby(s,p):
					sheltered = sheltered or enclosed(s,p)
	var result := 2 if s.mode == "room" else 0
	for id: String in unique:
		result += int(COMFORT.get(id,0))
	if sheltered:
		result += 3
	return clampi(result, 1, 12)

static func sanctuary(score: int) -> Dictionary:
	return {"item":"sanctuary", "role":"Sanctuary", "left":float(120 + score * 30),
		"effects":{"stamina":1 + floori(float(score)/3.0), "xp":score * 0.01, "resistance":score * 0.01}}

static func rest(s: State) -> void:
	s.craft.buffs.Sanctuary = sanctuary(hearth(s))

static func garden(s: State, p: Vector2i, cmd: String) -> void:
	if not Works.nearby(s, p) or not s.craft.plots.has(p):
		return
	var plot: Dictionary = s.craft.plots[p]
	if cmd in SOW and plot.stage == 0:
		if not s.trade({"seed":1}, {}):
			s.notify("Bring a seed from Martha.")
			return
		plot.stage = 1
		plot.crop = SOW[cmd]
		plot.growth = 0
		s.sound("plant")
		s.notify("%s planted. %s" % [CROPS[plot.crop][0], "Water before bed." if not plot.wet else "The soil is wet."])
	elif cmd == "water" and not plot.wet and plot.stage == 1:
		if not Irrigation.spend(s,p): return
		plot.wet = true
		s.sound("pour")
		s.notify("Watered. Check again tomorrow.")
	elif cmd == "harvest" and plot.stage == 2:
		var amount := int(plot.amount) + clampi(int(s.mod("garden")), 0, 2) + int(s.count("garden_fork") > 0)
		var crop: String = plot.get("crop","carrot")
		var goods := {crop:amount, "seed":1}
		if not s.trade({}, goods):
			s.notify("Make room for the crop and seed. They stay here.")
			return
		preload("res://journey/nodes.gd").receipt(s,p,"garden",goods)
		plot.stage = 0
		plot.erase("amount")
		plot.erase("crop")
		plot.erase("growth")
		s.sound("harvest")
		s.notify("Gathered " + Stock.list(goods))
		s.award("farming", 12)

static func henhouse(s: State, p: Vector2i, cmd: String) -> void:
	if not Works.nearby(s, p) or not s.craft.hens.has(p):
		return
	var hen: Dictionary = s.craft.hens[p]
	if cmd == "feed" and not hen.fed:
		if not s.trade({"carrot":1}, {}):
			s.notify("Grow a carrot in a garden first.")
			return
		hen.fed = true
		s.sound("plant")
		s.notify("%s has had her fill. One egg tomorrow." % hen.name)
	elif cmd == "eggs" and int(hen.eggs) > 0:
		if not s.trade({}, {"egg":hen.eggs}):
			s.notify("Make room for the eggs first.")
			return
		s.notify("Gathered %d eggs." % hen.eggs)
		hen.eggs = 0
		s.sound("harvest")
		s.award("farming", 6)

static func can_open(s: State, key: Variant) -> bool:
	if key is String and key == HOME_CHEST:
		return s.mode == "room" and s.place == "home" and s.near("chest")
	return key is Vector2i and Works.nearby(s, key) and "chest" in s.blocks.get(key, [])

static func transfer(s: State, key: Variant, deposit: bool, id: String, n: int) -> bool:
	if not can_open(s, key) or not s.craft.chests.has(key):
		return false
	# Gear is moved by instance so its condition and affix follow it.
	if Stock.base(id) in Stock.WEAPONS or Stock.base(id) in Stock.ARMOR:
		s.notify("Choose a specific piece of gear.")
		return false
	var chest: Dictionary = s.craft.chests[key]
	var ok := Stock.move(s.bag, chest, id, n, Stock.CHEST) if deposit else Stock.move(chest, s.bag, id, n, Stock.CAPACITY)
	if ok:
		Food.chest_move(s,key,deposit,id,n)
		s.sound("loot")
		s.notify(("Stored " if deposit else "Took ") + Stock.list({id:n}))
	else:
		s.notify("Check stock and space on both sides.")
	return ok

static func chest_panel(s: State, key: Variant, deposit: bool) -> Dictionary:
	if not can_open(s, key) or not s.craft.chests.has(key):
		return {"title":"Storage", "body":"Stand near the chest first.", "rows":[s.row("back","Return")]}
	var suffix := "home" if key is String else "%d:%d" % [key.x, key.y]
	var chest: Dictionary = s.craft.chests[key]
	var src: Dictionary = s.bag if deposit else chest
	var toggle := "take" if deposit else "put"
	var rows := [s.row("store:%s:%s" % [toggle,suffix], "Switch to " + ("withdraw" if deposit else "deposit"))]
	if key is String and key==HOME_CHEST:
		rows.append(s.row("go:pantry:store","Kitchen larder","Icebox and open shelf","stew"))
	var location: Variant = "bag" if deposit else key
	var instances: Array = Gear.items(s, location)
	var equipped: Dictionary = s.craft.get("gear", {})
	for item: Dictionary in instances:
		var item_id := str(item.id)
		if deposit and item_id in [str(equipped.get("equipped_weapon", "")), str(equipped.get("equipped_armor", ""))]:
			continue
		var action := "geartransfer:%s:%s:%s" % ["put" if deposit else "take", item_id, suffix]
		rows.append(s.row(action, Gear.label(item), "Move this piece of gear", str(item.kind)))
	for id: String in src:
		if Stock.base(id) in Stock.WEAPONS or Stock.base(id) in Stock.ARMOR:
			continue
		var amount := int(src[id])
		if amount <= 0:
			continue
		var owner: Dictionary = s.flags if deposit else s.flags.get("chest_food",{}).get(key,{})
		var hint := Food.hint(s.day,owner,id,amount)
		if hint!="": hint=" · "+hint
		var cmd := "put" if deposit else "take"
		var action := "transfer:%s:%s:" % [cmd,id]
		rows.append(s.row(action + "1:" + suffix, Stock.title(id), "Move 1 of %d" % amount+hint, Stock.base(id)))
		if amount > 1:
			rows.append(s.row(action + "%d:" % amount + suffix, "All %d %s" % [amount, Stock.title(id)], "Move the entire stack"+hint, Stock.base(id)))
	return {"title":"Store items" if deposit else "Take items", "body":"Pack %d/%d    ·    Chest %d/%d    ·    Equipped gear stays with you." % [Stock.slots(s.bag),Stock.CAPACITY,Stock.slots(chest),Stock.CHEST], "rows":rows}

static func _wall_rows(s: State, p: Vector2i, rows: Array) -> String:
	var laid := Build.brick_count(s,p)
	var suffix := ":%d:%d:%d" % [p.x,p.y,s.craft.serial]
	var detail := "Timber frame  ·  Lay bricks over the plaster, then paint both sides."
	if laid < 0:
		rows.append(s.row("mason:bed"+suffix, "Spread mortar", "1 Mortar  ·  %d held" % s.count("mortar"), "mortar"))
		rows.append(s.row("page:recipe:mortar", "Mix mortar by hand", "1 Stone and 1 Herb", "herb"))
	elif laid < Build.BRICKS:
		var remaining := Build.BRICKS-laid
		var course := Build.course_size(laid)
		detail = "%d / %d laid  ·  %d bricks in your pack" % [laid,Build.BRICKS,s.count("fired_brick")]
		rows.append(s.row("mason:brick"+suffix, "Lay one brick", "1 Fired brick", "fired_brick"))
		if course > 1 and remaining > course:
			rows.append(s.row("mason:course"+suffix, "Finish this row", "%d Fired bricks" % course, "fired_brick"))
		if remaining > 1:
			rows.append(s.row("mason:finish"+suffix, "Finish the wall", "%d Fired bricks" % remaining, "wall"))
	else:
		var color := Build.wash(s,p)
		var finish := "Fired brick" if color == "" else str(Build.WASHES[color][0])
		detail = "%s  ·  Paint covers both sides. Pigment is spent when applied." % finish
		for shade: String in Build.WASHES:
			if shade == color:
				continue
			var item: String = Build.WASHES[shade][1]
			var hint := "1 %s  ·  %d held" % [Stock.title(item),s.count(item)]
			rows.append(s.row("mason:"+shade+suffix, "Paint " + str(Build.WASHES[shade][0]).to_lower(), hint, item))
	if laid < Build.BRICKS:
		rows.append(s.row("page:recipe:fired_brick", "Fire 42 bricks", "Furnace  ·  3 Stone and 1 Wood", "furnace"))
	rows.append(s.row("go:craft:build","Building tools","Add another layer or salvage the top piece."))
	return detail

static func block_panel(s: State, p: Vector2i) -> Dictionary:
	if not Works.nearby(s, p) or not s.blocks.has(p):
		return {"title":"Homestead","body":"Come closer to your building.","rows":[s.row("back","Return")]}
	var rows: Array = []
	var layers := PackedStringArray()
	var detail := ""
	for id: String in s.blocks[p]:
		layers.append(Stock.title(id))
		var tail := ":%d:%d" % [p.x,p.y]
		match id:
			"wall":
				detail = _wall_rows(s,p,rows)
			"garden":
				var plot: Dictionary = s.craft.plots[p]
				detail = "Rain waters open plots. Dry soil waits. A roof in winter adds one more to your harvest."
				var crop: String = plot.get("crop","carrot")
				var spec: Array = CROPS[crop]
				if plot.stage == 0:
					for cmd: String in SOW:
						var entry: Array = CROPS[SOW[cmd]]
						var days := "one night" if entry[1] == 1 else "two nights"
						var hint := "1 seed (%d held)   ·   Water for %s   ·   +1 in %s" % [s.count("seed"),days,entry[4]]
						rows.append(s.row(cmd+tail, "Plant " + str(entry[0]).to_lower(), hint, SOW[cmd]))
				elif plot.stage == 1:
					var nights := int(spec[1]) - int(plot.get("growth",0))
					var unit := "night" if nights == 1 else "nights"
					detail = "%s   ·   %d watered %s left. %s" % [spec[0], nights, unit, "Watered today." if plot.wet else "The soil is dry."]
					if not plot.wet:
						var cost := Irrigation.price(s,p)
						if cost.is_empty():
							detail += " " + Irrigation.EMPTY
						else:
							rows.append(s.row("water"+tail,"Water the soil",cost,"garden"))
				else:
					var count := int(plot.amount) + clampi(int(s.mod("garden")), 0, 2) + int(s.count("garden_fork") > 0)
					rows.append(s.row("harvest"+tail, "Gather %d %s" % [count,str(spec[0]).to_lower()], "Returns one seed to plant again.", crop))
			"coop":
				var hen: Dictionary = s.craft.hens[p]
				detail = "%s   ·   %s   ·   %d eggs" % [hen.name, "Fed" if hen.fed else "Hungry", hen.eggs]
				if not hen.fed:
					rows.append(s.row("feed"+tail,"Feed the hen","One carrot for an egg tomorrow.", "carrot"))
				if hen.eggs > 0:
					rows.append(s.row("eggs"+tail,"Gather eggs","Take %d to the kitchen." % hen.eggs, "egg"))
			"bed":
				var score := hearth(s)
				var boon := sanctuary(score)
				detail = "Hearth %d  ·  Sanctuary lasts %ds." % [score,boon.left]
				rows.append(s.row("go:root:rest","Sleep until dawn", Works.describe(boon.effects),"bed"))
			"flag":
				rows.append(s.row("go:social:town", "Manage settlement"))
			"hopper":
				var turn := int(s.craft.rot[p])
				var line := Works.route(s,p)
				var status: String = line.error if line.error != "" else "Outlet %s" % line.dest
				detail = "Flow %s  ·  %s\nConnect a chest to a furnace and the furnace to another chest. Use up to 10 hoppers per line. Feed 2 ore and 1 wood." % [Build.DIRECTIONS[turn], status]
				rows.append(s.row("turn"+tail, "Turn the hopper", "Next direction " + Build.DIRECTIONS[(turn+1)%4]))
			"chest":
				return chest_panel(s, p, true)
			"table": return Smith.table(s, p)
			"workbench","brew","stove","furnace","campfire","anvil","loom","arcane":
				rows.append(s.row("page:recipes:" + id + tail, "Use " + Book.STATIONS[id], Book.BLOCKS[id][3], id))
	if rows.is_empty():
		rows.append(s.row("go:craft:build","Building tools","Add another layer or salvage the top piece."))
	return {"title":" · ".join(layers),"body":detail if detail != "" else "Local Hearth   ·   %d / 12" % hearth(s), "rows":rows}
