extends RefCounted

## The coordinator owns input and time. This module operates only on the
## supplied slot, and never recreates gardens or jobs on scene changes.
const State = preload("res://core/state.gd")
const Food = preload("res://craft/perishables.gd")
const Stock = preload("res://craft/stock.gd")
const Gear = preload("res://craft/gear.gd")
const Book = preload("res://craft/book.gd")
const Build = preload("res://craft/building.gd")
const Firewood = preload("res://community/firewood.gd")
const Works = preload("res://craft/workshop.gd")
const Nutrition = preload("res://journey/nutrition.gd")
const Smith = preload("res://craft/smithy.gd")
const Home = preload("res://craft/home.gd")
const Arms = preload("res://combat/catalog.gd")
const Swimming = preload("res://journey/swimming.gd")

func start(s: State) -> void:
	if not s.craft.is_empty():
		return
	s.craft = {
		"serial":1, "jobs":{}, "mastery":{}, "finished":0, "collected":0, "buffs":{},
		"last_day":s.day, "plots":{}, "hens":{}, "next_hen":1, "chests":{"home":{}},
		"hoppers":{}, "pulse":0.0, "armor":"", "turn":0, "rot":{}, "paid":{},
		"prints":{}, "print_rot":{}, "history":[]
	}
	# The opening provisions have the same grace as earlier records.
	Stock.trade(s, {}, {"wood":8,"stone":4,"herb":3,"berry":3,"carrot":1,"seed":3,"poultice":2},0,{})

func trade(s: State, cost: Dictionary, gain: Dictionary, gold_delta: int = 0) -> bool:
	return Stock.trade(s, cost, gain, gold_delta)

func tick(s: State, dt: float) -> void:
	Works.tick(s, dt)

func day(s: State) -> void:
	Food.day(s)
	Home.day(s)

func rest(s: State) -> void:
	Home.rest(s)

func bonus(s: State, key: String) -> float:
	return Works.bonus(s, key) + Smith.bonus(s, key)

func solid(s: State, p: Vector2i) -> bool:
	return Build.obstructs(s.blocks.get(p, []))

func layer(id: String) -> int:
	return Build.layer(id)

func footprint(s: State, p: Vector2i, id: String) -> Dictionary:
	return Build.footprint(s, p, id)

func can_place(s: State, p: Vector2i, id: String) -> String:
	return Build.check(s, p, id)

func place_block(s: State, p: Vector2i, id: String) -> bool:
	var error := Build.check(s, p, id, true)
	if error != "":
		s.notify(error)
	return error == ""

func rotate(s: State) -> void:
	s.craft.turn = (int(s.craft.turn) + 1) % 4
	s.notify("Direction " + Build.DIRECTIONS[s.craft.turn])

func undo(s: State) -> bool:
	return Build.undo(s)

func _categorized(row: Dictionary, category: String, item: String, count: int) -> Dictionary:
	row.category = category
	row.short_name = Stock.title(Stock.base(item))
	row.grade = Stock.grade(item)
	row.amount = count
	return row

func _pack_suggestion(s: State, id: String) -> String:
	# Point straight from ingredients to the station and live recipe costs.
	var idea: String = {"wood":"prospector_pick","iron":"prospector_pick","crystal":"prospector_pick",
		"herb":"poultice","stone":"axe","carrot":"stew","fish":"camp_fish","meat":"skewer",
		"hide":"hide_coat","ore":"iron","egg":"omelet","essence":"rune"}.get(id,"")
	if idea=="":
		return "Plant and water in a garden before bed." if id=="seed" else ""
	var recipe: Dictionary = Book.RECIPES[idea]
	if s.chapter < int(recipe.get("chapter",1)):
		return ""
	var parts := PackedStringArray()
	for cost: Array in recipe.cost:
		parts.append("%s %d/%d"%[Stock.title(cost[0]),s.count(cost[0]),cost[1]])
	return "%s  ·  %s\n%s"%[Stock.title(idea),Book.STATIONS[recipe.station],"   ".join(parts)]

func _pack(s: State) -> Dictionary:
	var rows: Array = []
	var equipped: String = s.craft.armor
	var sorted_items := s.bag.keys()
	sorted_items.sort()
	var gear: Array = []
	var supplies: Array = []
	for item: String in sorted_items:
		var id := Stock.base(item)
		var title := "%s   ×%d" % [Stock.title(item), s.count(item)]
		if Book.MEALS.has(id):
			rows.append(_categorized(s.row("page:eat:" + item, title, Works.meal_label(item), id), "Food",item,s.count(item)))
		elif item == "berry":
			supplies.append(_categorized(s.row("page:uses:berry",title,"Eat one or see recipes","berry"),"Food",item,s.count(item)))
		elif item == "apple":
			supplies.append(_categorized(s.row("page:uses:apple",title,"+6 HP, +16 food, +4 stamina","apple"),"Food",item,s.count(item)))
		elif item == Swimming.FINS:
			var wearing := Swimming.equipped(s)
			var hint := "Equipped · Take off" if wearing else "Wear for faster swimming"
			gear.append(_categorized(s.row("fins:off" if wearing else "fins:on",title,hint,"fish"),"Gear",item,s.count(item)))
		elif id == "sword_oil":
			rows.append(_categorized(s.row("oil", title, Book.TOOLS[id], id), "Materials",item,s.count(item)))
		elif id == "poultice":
			rows.append(_categorized(s.row("eat:" + item, title, Book.TOOLS[id], id), "Food",item,s.count(item)))
		elif Book.KIT.has(id) or id in Stock.WEAPONS:
			continue
		else:
			var supply := _categorized(s.row("page:uses:" + item, title, Book.TOOLS.get(id, "See uses"), id), "Materials",item,s.count(item))
			var suggestion := _pack_suggestion(s,item)
			if suggestion!="":
				supply.description = suggestion
			supplies.append(supply)
	for item: Dictionary in Gear.items(s, "bag"):
		var equipped_id: String = str(s.craft.gear.equipped_weapon) if Gear.base(item.kind) in Gear.WEAPONS else str(s.craft.gear.equipped_armor)
		var active: bool = item.id == equipped_id
		var is_armor := Gear.base(item.kind) in Gear.ARMOR
		var hint := "Remove armor" if active and is_armor else ("Equipped · In hand" if active else "Equip this piece")
		var command := "gear-unequip:" if active and is_armor else "gear-equip:"
		var base := Gear.base(item.kind)
		var row := _categorized(s.row(command + item.id, Gear.label(item), hint, base), "Gear",item.kind,1)
		row.equipped = active
		row.held = active and not is_armor
		row.condition = item.durability
		row.trait_name = "" if item.affix=="plain" else str(item.affix).capitalize()
		if Arms.WEAPONS.has(base):
			var spec: Dictionary = Arms.WEAPONS[base]
			row.attributes = "%d base damage  ·  %d stamina" % [spec.base,spec.cost]
			row.description = spec.detail
		elif Book.KIT.has(base):
			row.description = Works.describe(Book.KIT[base])
		gear.append(row)
	rows.append_array(gear)
	rows.append_array(supplies)
	for row: Dictionary in rows:
		var food_id := str(row.id).get_slice(":",2)
		var life := Food.hint(s.day,s.flags,food_id,s.count(food_id))
		if not life.is_empty():
			row.freshness = life
	rows.append(s.row("page:recipes","Recipe book","Craft, cook and brew"))
	var statuses := PackedStringArray()
	for role: String in s.craft.buffs:
		var buff: Dictionary = s.craft.buffs[role]
		statuses.append("%s %ds" % [role, ceili(buff.left)])
	var body := "In hand: %s   ·   %d / %d slots   ·   %dg" % [Stock.title(s.weapon),Stock.slots(s.bag), Stock.CAPACITY, s.gold]
	if equipped != "":
		body += "   ·   "+Stock.title(equipped)
	if not statuses.is_empty():
		body += "\n" + "    ".join(statuses)
		rows.push_front(s.row("page:boons", "Active effects", "View bonuses and time remaining"))
	return {"title":"Pilgrim’s pack", "body":body,"rows":rows,
		"pack":{"hand":Stock.title(s.weapon),"armor":Stock.title(equipped),"gold":s.gold,
			"used":Stock.slots(s.bag),"limit":Stock.CAPACITY,"effects":"    ".join(statuses)},
		"filters":["All","Food","Gear","Materials"]}

func _boons(s: State) -> Dictionary:
	var descriptions := PackedStringArray()
	for role: String in s.craft.buffs:
		var buff: Dictionary = s.craft.buffs[role]
		descriptions.append("%s   ·   %ds   ·   %s" % [Stock.title(buff.item), ceili(buff.left), Works.describe(buff.effects)])
	return {"title":"At your hearth","body":"\n".join(descriptions),"rows":[s.row("back","Return to pack")]}

func _uses(s: State, item: String) -> Dictionary:
	var rows: Array = []
	for id: String in Book.RECIPES:
		var rec: Dictionary = Book.RECIPES[id]
		if s.chapter >= int(rec.get("chapter", 1)) and Stock.bill(rec.cost, 1).has(item):
			rows.append(s.row("page:recipe:" + id, Stock.title(id), Book.STATIONS[rec.station], id))
	for piece: String in Book.BLOCKS:
		if Build.cost(s,piece).has(item):
			rows.append(s.row("page:build", "Construction", "Use in buildings such as a " + Stock.title(piece), piece))
			break
	var detail: String = Book.TOOLS.get(item, "Bring this stock to a workshop or a trader.")
	if item == "seed":
		detail = "Build a garden, then plant and water before bed. Grow carrots, rosehips or herbs."
	elif item == "berry":
		detail = "%d%% full · Keep two berries to make trail mix." % ceili(Nutrition.level(s))
		rows.push_front(s.row("eat:berry","Eat one berry","+4 HP, +10 food, +3 stamina","berry"))
	elif item == "apple":
		detail = "%d%% full · Pick fruit today and keep the tree for tomorrow." % ceili(Nutrition.level(s))
		rows.push_front(s.row("eat:apple","Eat an apple","+6 HP, +16 food, +4 stamina","apple"))
	elif item == "carrot":
		detail = "Cook root stew at a stove or feed a hen at the coop."
	if rows.is_empty():
		rows.append(s.row("back","Return to pack"))
	return {"title":Stock.title(item),"body":detail,"rows":rows}

func _eat_page(s: State, item: String) -> Dictionary:
	var dish := Works.meal_info(item)
	var body := Works.meal_label(item)
	var label := "Eat one"
	if dish.role == "Spirit":
		label = "Drink one"
	if s.craft.buffs.has(dish.role):
		var old: Dictionary = s.craft.buffs[dish.role]
		body += "\nReplaces %s with %ds left." % [Stock.title(old.item), ceili(old.left)]
		label = "Replace " + Stock.title(old.item)
	return {"title":dish.name,"body":body,"rows":[s.row("eat:"+item,label,Stock.title(item),Stock.base(item)),s.row("back","Keep it for later")]}

func _build(s: State) -> Dictionary:
	if s.mode != "field":
		return {"title":"Construction","body":"Go outside to build.","rows":[s.row("back","Return")]}
	var rows: Array = []
	for piece: String in Book.BLOCKS:
		var bill := Build.cost(s, piece)
		var name := Stock.title(piece) + "    ·    " + Stock.list(bill)
		var cmd := "page:flag" if piece == "flag" else "do:build:" + piece
		rows.append(s.row(cmd,name,Book.BLOCKS[piece][3],piece))
	if not s.blocks.is_empty():
		rows.push_front(s.row("do:build:remove","Salvage top piece","Recover supplies except paint. Empty storage and stations first."))
		if not s.craft.history.is_empty():
			rows.append(s.row("undo","Undo last placement","Recover materials within reach. Up to 10 placements."))
		rows.append(s.row("page:capture","Copy building plan","Record the 5 × 5 tiles centered on you."))
	if not s.craft.prints.is_empty():
		rows.push_front(s.row("do:build:blueprint","Place copied plan",Stock.list(Build.price(s,s.craft.prints))))
	return {"title":"Build a refuge", "body":"Build within 16 tiles of Haven or a flag. Set campfires, lights, bridges and floors farther afield.\n%d wood   ·   %d stone   ·   %d iron" % [s.count("wood"),s.count("stone"),s.count("iron")], "rows":rows}

func _recipes(s: State) -> Dictionary:
	var rows: Array = []
	var distant: Array = []
	for id: String in Book.STATIONS:
		var key: Variant = Works.station_key(s, id)
		var label := "Ready to use" if id != "hand" else "Anywhere"
		if key != null:
			if s.craft.jobs.has(key):
				label = "Batch ready" if s.craft.jobs[key].done else "Working"
			rows.append(s.row("page:recipes:" + id, Book.STATIONS[id],label,id))
		else:
			distant.append(s.row("page:recipes:" + id, Book.STATIONS[id], "Browse · visit the station to make",id))
	rows.append(s.row("page:arms", "Weapons by style", "Find recipes, stations and chapter unlocks", "sword"))
	rows.append_array(distant)
	var body := "Step up to a station to use it. The home stove turns a carrot and herb into stew."
	if not s.craft.jobs.is_empty():
		rows.push_front(s.row("page:jobs","Work in progress","%d batches running or waiting for collection" % s.craft.jobs.size()))
	return {"title":"Recipe book","body":body,"rows":rows}

func _arms(s: State) -> Dictionary:
	var rows: Array = []
	var carried := 0
	for id: String in Stock.WEAPONS:
		var recipe: Dictionary = Book.RECIPES[id]
		var chapter := int(recipe.get("chapter",1))
		var hint: String = Book.STATIONS[recipe.station]
		if s.count(id) > 0:
			hint += "   ·   " + ("Equipped" if s.weapon == id else "In pack")
			carried += 1
		elif chapter > s.chapter:
			hint += "   ·   Chapter %d" % chapter
		else:
			hint += "   ·   " + Stock.list(Stock.bill(recipe.cost,1))
		var name: String = Arms.WEAPONS.get(id,{}).get("name",Stock.title(id))
		rows.append(s.row("page:recipe:" + id, name, hint, id))
	var body := "%d of %d styles in your pack. Weapons use stamina. Anvil patterns and runes stay with a style." % [carried,Stock.WEAPONS.size()]
	return {"title":"Arms and armor", "body":body,"rows":rows}

func _jobs(s: State) -> Dictionary:
	var rows: Array = []
	for key: Variant in s.craft.jobs:
		var job: Dictionary = s.craft.jobs[key]
		var label := str(Book.STATIONS[job.station]) + " " + (str(key) if key is Vector2i else "in the tavern")
		var route := "page:recipes:" + str(job.station) + _suffix(key)
		rows.append(s.row(route, label, Stock.list(job.output) + (" ready" if job.done else " in %ds" % ceili(job.seconds))))
	if rows.is_empty():
		rows.append(s.row("back","Return"))
	return {"title":"Station orders","body":"Return to the station to collect or cancel. Close menus to resume production.","rows":rows}

func _suffix(key: Variant) -> String:
	return ":%d:%d" % [key.x,key.y] if key is Vector2i else ""

func _requested(parts: PackedStringArray, index: int) -> Variant:
	if parts.size() > index + 1:
		return Vector2i(int(parts[index]), int(parts[index+1]))
	return null

func _station(s: State, kind: String, requested: Variant) -> Dictionary:
	var key: Variant = Works.station_key(s, kind, requested)
	var rows: Array = []
	var body := "Select a recipe to see yields and ingredients."
	if key == null:
		body = "Visit this station before starting a recipe."
	elif s.craft.jobs.has(key):
		var job: Dictionary = s.craft.jobs[key]
		if job.done:
			body = "Ready   ·   " + Stock.list(job.output)
			rows.append(s.row("claim:" + kind + _suffix(key),"Collect", "Extra stock waits here if the pack fills."))
		else:
			body = "Making %s   ·   %ds left. Close menus to resume." % [Stock.list(job.output), ceili(job.seconds)]
			rows.append(s.row("cancel:" + kind + _suffix(key), "Cancel batch", "Recover " + Stock.list(job.inputs)))
	if kind=="workbench" and key is String and key=="workbench":
		var delivery := Firewood.bench(s)
		if delivery:rows.append(delivery)
	for id: String in Book.RECIPES:
		var rec: Dictionary = Book.RECIPES[id]
		if rec.station != kind or s.chapter < int(rec.get("chapter",1)):
			continue
		var label := Stock.title(id)
		var hint := Stock.list(Stock.bill(rec.cost, 1))
		if rec.has("time"):
			hint += "   ·   %ds" % rec.time
		rows.append(s.row("page:recipe:" + id + _suffix(requested), label, hint, id))
	if key != null and kind == "stove":
		rows.append(s.row("go:kitchen:table","Harold’s tasting table","Cook regional dishes with wild seasonings.","root_glaze"))
	if key != null and kind in ["arcane","anvil"]:
		body = Smith.caption(s) + "\n"
		body += "Patterns follow the weapon style. After the first temper, choose a specialization and replace it at any anvil." if kind == "anvil" else "One rune per style. Binding another replaces the current rune."
		rows.append_array(Smith.menu(s,kind,_suffix(requested)))
	return {"title":Book.STATIONS[kind],"body":body,"rows":rows}

func _recipe(s: State, id: String, requested: Variant) -> Dictionary:
	var rec: Dictionary = Book.RECIPES[id]
	var details: String = Book.TOOLS.get(id, "")
	if Book.MEALS.has(id):
		details = Works.meal_label(id)
	elif Book.KIT.has(id):
		details = Works.describe(Book.KIT[id])
	elif id in Stock.WEAPONS:
		var spec: Dictionary = Arms.WEAPONS.get(id, {})
		if not spec.is_empty():
			details = "%s   ·   %d base damage   ·   %.1f tiles   ·   %d stamina\n%s" % [spec.name,spec.base,spec.reach,spec.cost,spec.detail]
	elif id == "iron":
		details = "One batch yields 2 iron. Fire takes 10s per batch."
	var cost := Stock.bill(rec.cost, 1)
	var required := PackedStringArray()
	for ingredient: String in cost:
		var amount := s.count(ingredient)
		if ingredient == "ale":
			for grade: int in range(1,5):
				amount += s.count("ale@%d" % grade)
		required.append("%s %d/%d" % [Stock.title(ingredient),amount,cost[ingredient]])
	var body := "%s   ·   %s\n%s" % [Book.STATIONS[rec.station], "  ·  ".join(required), details]
	var rows: Array = []
	var chapter := int(rec.get("chapter",1))
	if s.chapter < chapter:
		rows.append(s.row("back", "Learn in chapter %d" % chapter, "Return to the recipe book."))
		return {"title":Stock.title(id),"body":body,"rows":rows}
	for seasoned: bool in [false,true]:
		if seasoned and rec.station != "stove":
			continue
		for batch: int in [1, 3]:
			if batch > 1 and (id in Stock.WEAPONS or id in Stock.ARMOR or id in ["garden_fork","prospector_pick","waystone",Swimming.FINS]):
				continue
			var plan := Works._prepare(s, id, batch, seasoned, requested)
			var label := "Season" if seasoned else ("Start" if rec.has("time") else "Make")
			var result: Dictionary = plan.get("output",{id:batch*int(rec.get("count",1))})
			var hint: String = plan.error
			if hint == "":
				hint = Stock.list(plan.inputs)
				if plan.seconds > 0:
					hint += "   ·   %ds" % plan.seconds
			elif seasoned:
				hint = "+1 herb per serving. " + hint
			var cmd := "make:%s:%d:%d:%d" % [id,batch,int(seasoned),s.craft.serial] + _suffix(requested)
			rows.append(s.row(cmd, label + " " + Stock.list(result), hint, id))
	# Link each intermediate to its own bill. Buttons do not grant
	# remote access to the station named in an ingredient recipe.
	for name: String in cost:
		if Book.RECIPES.has(name):
			rows.append(s.row("page:recipe:" + name, "How to make " + Stock.title(name), Book.STATIONS[Book.RECIPES[name].station], name))
	return {"title":Stock.title(id),"body":body,"rows":rows}

func panel(s: State, page: String) -> Dictionary:
	var parts := page.split(":")
	match parts[0]:
		"build": return _build(s)
		"flag":
			return {"title":"Found a settlement", "body":"Flags are permanent. Build over 32 tiles from Haven and other flags. Up to three settlements per journey.",
				"rows":[s.row("do:build:flag","Choose site",Stock.list(Build.cost(s,"flag"))),s.row("back","Keep exploring")]}
		"capture":
			return {"title":"Copy a plan", "body":"Replace your plan with the 5 × 5 layout around you. Brickwork, paint, stock, flags, crops and residents stay put.",
				"rows":[s.row("capture","Copy this layout"),s.row("back","Keep existing plan")]}
		"recipes":
			if parts.size() >= 2 and Book.STATIONS.has(parts[1]):
				return _station(s, parts[1], _requested(parts, 2))
			return _recipes(s)
		"recipe": return _recipe(s, parts[1], _requested(parts, 2))
		"arms": return _arms(s)
		"jobs": return _jobs(s)
		"boons": return _boons(s)
		"uses": return _uses(s,parts[1])
		"eat": return _eat_page(s,parts[1])
		"at": return Home.block_panel(s, _requested(parts,1))
		"chest": return Home.chest_panel(s, Home.HOME_CHEST, true)
		"store": return Home.chest_panel(s, Home.HOME_CHEST if parts[2] == "home" else _requested(parts,2), parts[1] == "put")
	return _pack(s)

func act(s: State, action: String) -> String:
	var args := action.split(":")
	match args[0]:
		"kindling": return Firewood.send(s,action)
		"mason":
			if args.size() == 5 and args[2].is_valid_int() and args[3].is_valid_int() and args[4].is_valid_int():
				Build.finish_wall(s,_requested(args,2),args[1],int(args[4]))
		"weapons": return "go:combat:gear"
		"fins":
			if args.size() == 2 and args[1] in ["on","off"]:
				Swimming.wear(s,args[1] == "on")
		"undo": undo(s)
		"share": Smith.share(s,_requested(args,1),args[3])
		"oil": Smith.oil(s)
		"specialize": Smith.specialize(s,args[1],int(args[2]),args[3],_requested(args,4))
		"temper": Smith.forge(s,"anvil",args[1],int(args[2]),_requested(args,3))
		"etch": Smith.forge(s,"arcane",args[1],int(args[2]),_requested(args,4),args[3])
		"capture":
			if Build.capture(s):
				return "back"
		"store": return "page:" + action
		"gear-equip":
			if args.size() != 2:return ""
			# A pause freezes the swing. The weapon that paid stamina and
			# took wear must still be the one that lands the blow.
			var item: Dictionary = s.craft.get("gear",{}).get("instances",{}).get(args[1],{})
			var weapon := Gear.base(item.get("kind","")) in Gear.WEAPONS
			var b := s.battle
			if weapon and (b.get("swing",0.)>0. or b.get("roll",0.)>0. or b.get("hurt",0.)>0.):
				s.notify("Finish the move before switching.")
				return ""
			var previous := s.weapon
			if Gear.equip(s,args[1]):
				if weapon and not b.is_empty():
					if previous!=s.weapon:
						b.echo=0
						b.echo_time=0.
					b.chain=0
					b.chain_time=0.
					b.attack_buffer=0.
				s.sound("pick")
				s.notify("Equipment selected.")
		"gear-unequip":
			if args.size() == 2 and Gear.unequip_armor(s,args[1]):
				s.sound("pick")
				s.notify("Armor removed.")
		"geartransfer":
			if args.size() >= 4 and args[1] in ["put","take"]:
				var key: Variant = Home.HOME_CHEST if args[3] == "home" else _requested(args,3)
				if key != null and Home.can_open(s,key) and Gear.transfer(s,key,args[1] == "put",args[2]):
					s.sound("loot")
					s.notify("Equipment moved.")
				else:
					s.notify("Check the chest, equipment and space.")
		"repair":
			if args.size() >= 3 and args[2].is_valid_int() and int(args[2]) == s.craft.serial and Works.station_key(s,"anvil",_requested(args,3)) != null and Gear.repair(s,args[1]):
				s.craft.serial += 1
				s.sound("craft")
				s.notify("Equipment repaired.")
			else:
				s.notify("Check the anvil, condition and materials.")
		"transfer":
			var key: Variant = Home.HOME_CHEST if args[4] == "home" else _requested(args, 4)
			if Home.transfer(s, key, args[1] == "put", args[2], int(args[3])) and args[2] == Swimming.FINS and s.count(Swimming.FINS) == 0:
				s.flags.erase("wearing_fins")

		"eat":
			if Works.eat(s, args[1], true) and args[1] != "poultice":
				return "back"
		"make":
			if args.size() < 5 or not args[2].is_valid_int() or args[3] not in ["0","1"] or not args[4].is_valid_int():
				s.notify("Choose a whole batch.")
				return ""
			if Works.make(s,args[1],int(args[2]),args[3] == "1",int(args[4]),_requested(args,5)):
				return "back"
		"claim", "cancel":
			var key: Variant = Works.station_key(s, args[1], _requested(args, 2))
			if key != null:
				Works.collect(s, key, args[0] == "cancel")
		"plant", "hedge", "herbs", "water", "harvest":
			var cell: Variant = _requested(args,1)
			if cell == null: return ""
			var plot: Dictionary = s.craft.plots.get(cell,{})
			var stage: int = plot.get("stage",-1)
			var wet: bool = plot.get("wet",false)
			Home.garden(s,cell,args[0])
			if stage != plot.get("stage",-1) or wet != plot.get("wet",false):
				return "plot_changed"
		"feed", "eggs":
			Home.henhouse(s, _requested(args,1), args[0])
		"turn":
			var p: Vector2i = _requested(args,1)
			if Works.nearby(s,p) and s.craft.hoppers.has(p):
				s.craft.rot[p] = (int(s.craft.rot[p]) + 1) % 4
				s.sound("place")
	return ""
