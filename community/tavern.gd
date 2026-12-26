extends RefCounted

## A dish has one owner. Moving food onto the slate transfers it from the
## pack to the inn. Unsold stock stays there until served or reclaimed.
const Firewood = preload("res://community/firewood.gd")
const State = preload("res://core/state.gd")
const Food = preload("res://craft/perishables.gd")
const TableTalk = preload("res://community/table_talk.gd")
const Notes = preload("res://community/guestbook.gd")
const Market = preload("res://community/market.gd")

const PATRONS := [
	["Nell, lamplighter", "stew", "There are thirty steps up that tower. Make it thick.", "I could light the hill on that."],
	["Cor, post rider", "trail_mix", "Something I can eat one-handed on the road?", "I'll keep a place in the mailbag for your letters."],
	["Mira, net mender", "fish_pie", "No one back home gets the crust quite right.", "Your cook has salt water in their veins."],
	["Venn, mine captain", "ale", "All seven of us made it out. Pour one for me.", "There's a room behind the fifth landing. Knock twice."],
	["Orla, bone setter", "tonic", "The next caravan needs me awake all night.", "I can feel my fingertips again."],
	["Senn, spice trader", "skewer", "Show me what makes this town worth a detour.", "Your shop has first refusal on my crystals."],
	["Lady Iven", "feast", "Father would never serve river fish at court. His loss.", "Set another place. I'm bringing the council."],
	["Ash League envoy", "ember_cordial", "I want a drink where nobody calls me sir.", "Put the next round on my trade account."],
]
# Signature dishes are a second preference. Keep regular orders available
# while players learn the recipes and bring seasoning home from expeditions.
# Each record gives patron, region, name of origin and a personal response.
const SIGNATURES := {
	"root_glaze":[0,0,"Haven","Honey and fennel. My father used to leave the sticky end of the spoon for me."],
	"fern_roll":[1,1,"Rotwood","Cedar salt! We carry it in the saddlebag to keep the damp out. Never thought of putting it on lunch."],
	"fire_ribs":[3,2,"Ashlands","That heat comes back twice. Save me the bone. I can make a whistle for the shift."],
	"tide_chowder":[2,3,"Drowned Depths","A mouthful of the old harbour. I can almost hear the ropes knocking on the masts."],
	"dune_cake":[4,4,"Bone Wastes","I used to grind sun anise for sailors who couldn't sleep. This is much kinder."],
	"dusk_fillet":[5,5,"Void","Violet on the tongue and stars behind my eyes. You've put a spice trader out of words."],
	"sunrise_roast":[6,6,"EDILAS","I thought the sugar was frost. For a moment I was six again, the first one awake in the house."]
}

# These are separate from the service pennants. Each region has a single
# lasting choice, recorded with the exact quality of the donated helping.
const REGIONAL_MEALS := {
	"root_glaze":["Nell shares the sweet roots with the tower keepers. The last lamp stays lit through supper.","A lamplighter wraps the roots for the morning climb and leaves two poultices for the road."],
	"fern_roll":["Cor pulls up a chair for the riders who brought the cedar salt home.","A rider wraps the roll for the wet road and leaves two poultices from the mailbag."],
	"fire_ribs":["Venn's crew pass the ribs around, trading stories of the hot stone below.","A miner packs the ribs for the long shift and leaves two poultices for your journey."],
	"tide_chowder":["Mira brings the net menders in from the river. They eat while the ropes dry.","A fisher takes the chowder downriver and leaves two poultices in thanks."],
	"dune_cake":["Orla cuts the cake into small squares for the night shift at the infirmary.","A caravan medic packs the cake and leaves two poultices for your pack."],
	"dusk_fillet":["Senn sets the fillet on a long table and invites the traders to sit together.","A spice trader wraps the fillet for a traveler and leaves two poultices at the bar."],
	"sunrise_roast":["Iven sets the roast among borrowed plates. Harold makes room for everyone.","A guest carries the roast to the road and leaves two poultices for the next crossing."]
}

static func _signature(item: String, diner: int) -> bool:
	var base := item.get_slice("@",0)
	return SIGNATURES.has(base) and SIGNATURES[base][0] == diner

static func _orders(inn: Dictionary, diner: int) -> String:
	var text := Market.title(PATRONS[diner][1])
	for item: String in inn.stock:
		if _signature(item,diner):
			text += " or " + Market.title(item.get_slice("@",0))
			break
	return text

static func _pennants(s: State) -> Dictionary:
	var inn: Dictionary = s.social.inn
	var flags: Dictionary = inn.get("pennants",{})
	var choices: Dictionary = inn.get("regional_meals",{})
	var text := "%d / 7 pennants  ·  +%d warmth\nMatch a guest and signature dish with 80 satisfaction. Choose a region for its story." % [flags.size(),flags.size()]
	var rows: Array = []
	if inn.table < 0:
		var held: Array = s.bag.keys()
		held.sort()
		for meal: String in held:
			var base := meal.get_slice("@",0)
			if REGIONAL_MEALS.has(base) and not choices.has(base) and Market.value(meal) > 0 and s.count(meal) > 0:
				var name := Market.title(meal)
				rows.append(_row(s,"supper","Share " + name,"Give 1 " + name + "   ·   +5 renown",meal))
				rows.append(_row(s,"travel","Pack " + name,"Give 1 " + name + "   ·   Receive 2 poultices",meal))
	else:
		text += "\nFinish current service before a regional table choice."
	for item: String in SIGNATURES:
		var entry: Array = SIGNATURES[item]
		var state := "Hung" if flags.has(entry[1]) else "Open"
		rows.append(s.row("page:pennant:" + item, str(entry[2]) + "  ·  " + state, Market.title(item) + "  ·  " + str(PATRONS[entry[0]][0]).get_slice(",",0), item))
	rows.append(s.row("back","Return to the bar"))
	return {"title":"The seven pennants","body":text,"rows":rows}

static func _pennant(s: State, item: String) -> Dictionary:
	if not SIGNATURES.has(item):
		return _pennants(s)
	var inn: Dictionary = s.social.inn
	var entry: Array = SIGNATURES[item]
	var status := "Hung" if inn.get("pennants",{}).has(entry[1]) else "Open"
	var text := "%s  ·  %s for %s\n\nMatch this guest to the dish with at least 80 satisfaction to hang the pennant and add 1 warmth to every service." % [status,Market.title(item),PATRONS[entry[0]][0]]
	if status == "Hung":
		text += "\n\n“%s”" % entry[3]
	var choices: Dictionary = inn.get("regional_meals",{})
	if choices.has(item):
		var record: Dictionary = choices[item]
		var option := 0 if record.get("choice","") == "supper" else 1
		text += "\n\n" + Market.title(record.get("meal",item)) + "  ·  " + REGIONAL_MEALS[item][option]
	else:
		text += "\n\nRegional table: one helping can be shared for +5 renown or packed for a traveler for 2 poultices. This choice is once per dish and separate from pennants."
	return {"title":str(entry[2]) + " pennant","body":text,"rows":[s.row("back","Return to pennants")]}

const RATES := ["Hearth price", "House price", "High table"]
const MULT := [1.35, 1.7, 2.3]
const PRICES := ["135% price, +15 satisfaction", "170% price, normal service", "230% price, −15 satisfaction"]

static func initial() -> Dictionary:
	return {
		"stock":{}, "total":0, "rep":0, "rate":1, "special":"", "star_used":false,
		"rev":0, "server":"", "table":-1, "seated":0, "seat_slot":0, "waiting":[], "dirty":0, "turns":0,
		"today":_ledger(), "last":{}, "note":"Harold lends you his bar. Put a cooked dish on the slate to invite your first guest."
	}

static func _ledger() -> Dictionary:
	return {"paid":0, "tips":0, "cost":0, "wages":0, "covers":0, "missed":0}

static func _guest(s: State) -> int:
	var inn: Dictionary = s.social.inn
	var pool := clampi(5 + floori(inn.rep / 10.0), 5, PATRONS.size())
	var seat: int = inn.turns
	if s.day == 1 and seat == 0:
		return 0
	var candidate := posmod(s.seed_value + s.day * 3 + seat, pool)
	# A named regular cannot be at two tables at once.
	var occupied := [int(inn.table)]
	for guest: Dictionary in inn.get("waiting",[]):
		occupied.append(int(guest.patron))
	for offset: int in pool:
		var person := (candidate + offset) % pool
		if person not in occupied:
			return person
	return candidate

static func _limit(inn: Dictionary) -> int:
	return 3 + int(Notes.invited(inn,"cor")) + (1 if inn.rep >= 15 else 0) + (2 if inn.server == "server" else 0)

# A bounded group of guests shares one stock and one day's ledger.
# Old saves have no waiting array and remain a valid one-table service.
static func _waiting(inn: Dictionary) -> Array:
	return inn.get("waiting", [])

static func _table_name(slot: int) -> String:
	return ["West table","East table","Window table"][clampi(slot,0,2)]

static func _capacity(inn: Dictionary) -> int:
	return 2 + int(inn.server == "server")

static func _occupancy(inn: Dictionary) -> int:
	return int(inn.table >= 0) + _waiting(inn).size()

static func _can_seat(inn: Dictionary) -> bool:
	return inn.turns < _limit(inn) and not inn.stock.is_empty() and inn.dirty < 3 + int(Notes.invited(inn,"iven")) and _occupancy(inn) < _capacity(inn)

static func _open_slot(inn: Dictionary) -> int:
	var used := [int(inn.get("seat_slot",0))]
	for guest: Dictionary in _waiting(inn):
		used.append(int(guest.get("slot",0)))
	for slot: int in _capacity(inn):
		if slot not in used:
			return slot
	return -1

static func _next_table(inn: Dictionary) -> void:
	var waiting: Array = _waiting(inn)
	if waiting.is_empty():
		inn.table = -1
		return
	var guest: Dictionary = waiting.pop_front()
	inn.table = guest.patron
	inn.seated = guest.seated
	inn.seat_slot = guest.get("slot",0)

static func _ambience(s: State) -> int:
	var decor: Dictionary = {}
	# Outdoor decorations belong to the actual inn in this record.
	var door:=Vector2(preload("res://world/southbank.gd").PLOTS.tavern) if s.flags.get("southbank",false) else Vector2(-1,-5)
	for tile: Vector2i in s.blocks:
		if Vector2(tile).distance_squared_to(door) <= 256.:
			for block: String in s.blocks[tile]:
				if block in ["lantern","campfire","stove","brew","table"]:
					decor[block] = true
	return 3 * (int(Firewood.warm(s)) + decor.size() + int(Notes.invited(s.social.inn,"nell"))) + int(s.social.inn.get("pennants",{}).size())

static func _price(inn: Dictionary, id: String) -> int:
	var value: float = Market.value(id) * MULT[inn.rate]
	if inn.special == id and not inn.star_used:
		value *= 1.2
	return roundi(value)

static func _score(s: State, item: String) -> int:
	var inn: Dictionary = s.social.inn
	var likes: bool = item.get_slice("@",0) == PATRONS[inn.table][1]
	var delay := maxi(0, s.minute - int(inn.seated) - (45 if inn.server == "server" else 0))
	if Notes.invited(inn,"venn"):
		delay = maxi(0,delay-30)
	var service := 6 if inn.server == "server" else 0
	var base := item.get_slice("@",0)
	if (Notes.invited(inn,"mira") and base in ["fish_pie","camp_fish"]) or (Notes.invited(inn,"senn") and base == "stew"):
		service += 10
	var match_bonus := 37 if _signature(item,inn.table) else (28 if likes else 0)
	var quality := 5 * Market.quality(item)
	var price_penalty := 15 * (int(inn.rate)-1)
	return clampi(60 + match_bonus + quality + service + _ambience(s) - int(inn.dirty)*9 - floori(delay/4.0) - price_penalty, 0, 100)

static func _tip(inn: Dictionary, score: int, price: int) -> int:
	var rate := 0.5 if score >= 95 else (0.3 if score >= 80 else (0.2 if score >= 60 else (0.1 if score >= 40 else 0.0)))
	return roundi(price * rate) + (2 if score >= 60 and Notes.invited(inn,"ash") else 0)

static func _reputation(score: int) -> int:
	return 10 if score >= 95 else (5 if score >= 80 else (3 if score >= 60 else (1 if score >= 40 else -2)))

static func _report(line: Dictionary) -> String:
	var net: int = line.paid + line.tips - line.wages - line.cost
	return "%d served, %d left   ·   %dg sales + %dg tips\n%sg food value + %dg wages   ·   %dg margin" % [line.covers, line.missed, line.paid, line.tips, line.cost, line.wages, net]

static func _row(s: State, cmd: String, label: String, detail: String = "", item: String = "") -> Dictionary:
	return s.row("bar:%d:%s:%s" % [s.social.inn.rev, cmd, item], label, detail, item if Market.value(item) else "")

static func _stock_rows(s: State, page: String) -> Array:
	var inn: Dictionary = s.social.inn
	var rows: Array = []
	if page == "list":
		for item: String in s.bag:
			if item.get_slice("@",0) in Market.FOODS and Market.value(item) > 0 and s.count(item) > 0:
				var detail := "%d held   ·   %dg a plate" % [s.count(item), _price(inn,item)]
				var base := item.get_slice("@",0)
				if SIGNATURES.has(base):
					detail += "   ·   For " + str(PATRONS[SIGNATURES[base][0]][0]).get_slice(",",0)
				rows.append(_row(s, "list", Market.title(item), detail, item))
		if rows.is_empty():
			rows.append(s.row("go:craft:recipes", "Find a recipe", "Try a stew, pie, tonic, ale or trail mix."))
	else:
		for item: String in inn.stock:
			rows.append(_row(s, page, Market.title(item), "%d on slate" % inn.stock[item], item))
	return rows

static func panel(s: State, page: String) -> Dictionary:
	var inn: Dictionary = s.social.inn
	var rows: Array = []
	var title := "The Rusty Tankard"
	var body := "%dg   ·   %d renown   ·   %d dirty plates   ·   Warmth +%d\n" % [s.gold, inn.rep, inn.dirty, _ambience(s)]
	if s.place != "tavern" or s.mode != "room":
		body += "Visit Harold in the tavern to serve.\n" + _report(inn.today)
	elif page in ["list", "take", "star"]:
		title = {"list":"List one helping", "take":"Return to pack", "star":"Today's special"}[page]
		body += {"list":"Offered food stays here until served or taken back.", "take":"Choose one helping to reclaim.", "star":"First serving earns 20% more, once today."}[page]
		rows = _stock_rows(s,page)
	elif page == "pennants":
		return _pennants(s)
	elif page.begins_with("pennant:"):
		return _pennant(s,page.get_slice(":",1))
	elif page == "hire":
		title = "Book one shift"
		body += "Wages paid now. Shift ends at midnight."
		rows.append(_row(s, "server", "Pip   ·   20g", "Third table, two more guests daily, faster service and +6 satisfaction"))
		rows.append(_row(s, "cleaner", "Ada   ·   15g", "Washes every plate, including those by the sink"))
	elif page == "books":
		title = "Harold's ledger"
		body += "Today\n" + _report(inn.today)
		if not inn.last.is_empty():
			body += "\nYesterday\n" + _report(inn.last)
		body += "\nFood uses base market value. Build a table, lantern, stove, campfire or brew stand within 16 tiles. Each kind adds 3 warmth."
		body += "\nMatch an order at 80 satisfaction to open the guestbook. At 15 renown, earn one more seat and unlock the crystal trade."
		rows.append(s.row("back", "Return to service"))
	else:
		if inn.table >= 0:
			var person: Array = PATRONS[inn.table]
			var wait := maxi(0, s.minute - int(inn.seated))
			var order := TableTalk.order(inn,Notes.GUESTS[inn.table],person[2])
			if inn.table == 0 and s.flags.get("depths",{}).get("verdict","") != "":
				order = "Some nights I let myself forget the mines. I just stand up in that tower and count the windows."
			body += "Serving %s at the %s   ·   Wants %s   ·   Waited %dm\n“%s”" % [person[0], _table_name(int(inn.get("seat_slot",0))).to_lower(), _orders(inn,inn.table), wait, order]
			# Put every table ahead of the menu, even with ten different dishes.
			var waiting: Array = _waiting(inn)
			for index: int in waiting.size():
				var guest: Dictionary = waiting[index]
				var person_waiting: Array = PATRONS[guest.patron]
				rows.append(_row(s,"attend","Attend " + str(person_waiting[0]),_table_name(int(guest.get("slot",0))) + "   ·   Wants " + _orders(inn,guest.patron) + "   ·   Waited %dm" % maxi(0,s.minute-int(guest.seated)),str(index)))
			for item: String in inn.stock:
				var score := _score(s,item)
				var price := _price(inn,item)
				rows.append(_row(s,"serve","Serve " + Market.title(item), "%dg + %dg tip   ·   %d/100" % [price, _tip(inn,score,price), score],item))
			rows.append(_row(s,"refuse","Send away","Lose 1 renown. Stock stays here."))
			if _can_seat(inn):
				var guest: Array = PATRONS[_guest(s)]
				rows.append(_row(s,"seat","Seat " + guest[0],"Wants " + _orders(inn,_guest(s)) + "   ·   %d/%d places occupied" % [_occupancy(inn),_capacity(inn)]))
		else:
			body += inn.note
			if _can_seat(inn):
				var guest: Array = PATRONS[_guest(s)]
				var seats := _limit(inn) - int(inn.turns)
				var left := "%d seats left today" % seats if seats != 1 else "Last seat today"
				rows.append(_row(s,"seat", "Seat " + guest[0], "Wants " + _orders(inn,_guest(s)) + "   ·   " + left))
			elif inn.turns >= _limit(inn):
				body += "\nLast call. New guests tomorrow."
			if inn.dirty > 0:
				rows.append(_row(s,"wash","Wash up","Clear %d dirty plates" % inn.dirty))
		if inn.table<0 and Firewood.waiting(s) and (s.near("bar") or s.near("harold")):
			if Firewood.age(s)>=Firewood.arrival(s):
				rows.push_front(s.row("bar:%d:broth:%d"%[inn.rev,Firewood.ticket(s).day],"Collect your stew","For the wood you sent with Rowan","stew"))
			else:
				rows.append(s.row("close","Wait for Rowan","Close the menu to let him finish the walk.","wood"))
		var total := 0
		for count: int in inn.stock.values():
			total += count
		var servings := "%d servings available" % total if total != 1 else "1 serving available"
		rows.append(s.row("page:list", "Stock the slate", servings))
		if not inn.stock.is_empty() and inn.table < 0:
			if not inn.star_used:
				rows.append(s.row("page:star","Set today's special", Market.title(inn.special) if inn.special else "+20% once"))
			rows.append(s.row("page:take", "Take a serving back"))
		if inn.table < 0:
			rows.append(_row(s, "rate", RATES[inn.rate], PRICES[inn.rate] + "   ·   Next " + RATES[(inn.rate+1)%3]))
			if inn.server == "":
				rows.append(s.row("page:hire", "Hire staff for today"))
		if not inn.get("answers",{}).is_empty():
			var unread: int = inn.answers.values().count(-1)
			rows.append(s.row("page:notes","Read the guestbook","%d waiting" % unread if unread else "Our regulars"))
		rows.append(s.row("page:pennants","Signature dishes","%d of 7 pennants   ·   Regional table choices once per dish" % inn.get("pennants",{}).size()))
		rows.append(s.row("page:books", "Check the books", "Shift · " + (inn.server.capitalize() if inn.server else "Solo")))
	return {"title":title,"body":body,"rows":rows, "portrait":"harold"}

static func _remove(inn: Dictionary, item: String) -> void:
	Food.debit(inn,{item:1})
	inn.stock[item] -= 1
	if inn.stock[item] == 0:
		inn.stock.erase(item)
		if inn.special == item:
			inn.special = ""

static func _serve(s: State, item: String) -> bool:
	var inn: Dictionary = s.social.inn
	var score := _score(s,item)
	var price := _price(inn,item)
	var tip := _tip(inn,score,price)
	var reputation := _reputation(score)
	if not s.trade({}, {}, price + tip):
		s.notify("Payment declined. The serving stays here.")
		return false
	var patron: Array = PATRONS[inn.table]
	var response: String = patron[3] if score >= 80 else ("Good to have something in my belly." if score >= 50 else "Next time I'll pack a lunch.")
	var signature := _signature(item,inn.table)
	var award := ""
	if score >= 80 and item.get_slice("@",0)==patron[1]:
		response = TableTalk.supper(s,Notes.GUESTS[inn.table],response)
	if score >= 80 and signature:
		var dish: Array = SIGNATURES[item.get_slice("@",0)]
		response = dish[3]
		if not inn.has("pennants"):
			inn.pennants = {}
		if not inn.pennants.has(dish[1]):
			inn.pennants[dish[1]] = true
			award = "\n" + dish[2] + " pennant   ·   +1 warmth"
	inn.note = "“%s”\n%d/100   ·   %dg + %dg tip   ·   %+d renown" % [response,score,price,tip,reputation]
	inn.note += award
	if score >= 80 and (item.get_slice("@",0) == patron[1] or signature):
		Notes.leave(inn,inn.table)
	if inn.special == item:
		inn.star_used = true
	_remove(inn,item)
	inn.today.covers += 1
	inn.total += 1
	inn.today.cost += Market.value(item)
	inn.today.paid += price
	inn.today.tips += tip
	inn.rep = maxi(0, inn.rep + reputation)
	if inn.server != "cleaner":
		inn.dirty += 1
	_next_table(inn)
	if inn.table>=0:
		# The next order replaces inn.note while other guests are seated.
		s.notify("%s  ·  “%s”" % [str(patron[0]).get_slice(",",0),response])
	s.award("social", 6)
	s.sound("coin")
	return true

static func act(s: State, p: PackedStringArray) -> String:
	var inn: Dictionary = s.social.inn
	if s.mode != "room" or s.place != "tavern" or p.size() != 4 or int(p[1]) != inn.rev:
		return ""
	var item := p[3]
	var cmd := p[2]
	if inn.table >= 0 and cmd not in ["list","serve","refuse","seat","attend"]:
		return ""
	var route := ""
	match cmd:
		"broth":
			if not Firewood.collect(s,item):return ""
			route="close"
		"supper", "travel":
			var base := item.get_slice("@",0)
			var choices: Dictionary = inn.get("regional_meals",{})
			if not REGIONAL_MEALS.has(base) or choices.has(base) or Market.value(item) < 1:
				return ""
			var gain := {"poultice":2} if cmd == "travel" else {}
			if not s.trade({item:1},gain):
				s.notify("Check the exact helping and make room for the exchange.")
				return ""
			if not inn.has("regional_meals"):
				inn.regional_meals = {}
			inn.regional_meals[base] = {"choice":cmd,"meal":item}
			if cmd == "supper":
				inn.rep += 5
			inn.note = REGIONAL_MEALS[base][0 if cmd == "supper" else 1]
			s.notify(inn.note)
			s.award("social",10)
			s.sound("quest")
			route = "back"
		"list":
			if item.get_slice("@",0) not in Market.FOODS or Market.value(item) < 1:
				return ""
			if not inn.stock.has(item) and inn.stock.size() >= 10:
				s.notify("The ten lines on the slate are full.")
				return ""
			var listed := Food.receipt(s.day,s.flags,{item:1})
			if not s.trade({item:1}, {}):
				return ""
			Food.credit(inn,listed)
			inn.stock[item] = int(inn.stock.get(item, 0)) + 1
			s.notify(Market.title(item) + " added to the slate.")
			route = "back"
		"take":
			if not inn.stock.has(item):
				return ""
			if not preload("res://craft/stock.gd").trade(s,{},{item:1},0,Food.receipt(s.day,inn,{item:1})):
				s.notify("Make room in your pack first.")
				return ""
			_remove(inn,item)
			route = "back"
		"star":
			if inn.star_used or not inn.stock.has(item):
				return ""
			inn.special = item
			route = "back"
		"seat":
			if not _can_seat(inn):
				return ""
			if inn.table >= 0:
				if not inn.has("waiting"):
					inn.waiting = []
				inn.waiting.append({"patron":_guest(s),"seated":s.minute,"slot":_open_slot(inn)})
			else:
				inn.table = _guest(s)
				inn.seated = s.minute
				inn.seat_slot = 0
			inn.turns += 1
		"attend":
			var waiting: Array = _waiting(inn)
			if not item.is_valid_int():
				return ""
			var index := int(item)
			if inn.table < 0 or index < 0 or index >= waiting.size():
				return ""
			var next: Dictionary = waiting[index]
			waiting[index] = {"patron":inn.table,"seated":inn.seated,"slot":inn.get("seat_slot",0)}
			inn.table = next.patron
			inn.seated = next.seated
			inn.seat_slot = next.get("slot",0)
		"rate":
			inn.rate = (inn.rate + 1) % 3
		"server","cleaner":
			var wage := 20 if cmd == "server" else 15
			if inn.server != "" or not s.trade({}, {}, -wage):
				s.notify("One paid shift per day. Check your gold.")
				return ""
			inn.server = cmd
			inn.today.wages += wage
			if cmd == "cleaner":
				inn.dirty = 0
			route = "back"
		"serve":
			if inn.table < 0 or not inn.stock.has(item) or not _serve(s,item):
				return ""
		"refuse":
			if inn.table < 0:
				return ""
			inn.rep = maxi(0, inn.rep-1)
			inn.today.missed += 1
			_next_table(inn)
			inn.note = "A place stands empty."
		"wash":
			inn.dirty = 0
			s.sound("pour")
		_:
			return ""
	inn.rev += 1
	return route

static func dawn(inn: Dictionary) -> void:
	if inn.table >= 0:
		inn.today.missed += 1
		inn.table = -1
	inn.today.missed += _waiting(inn).size()
	inn.waiting = []
	if Notes.invited(inn,"orla"):
		inn.dirty = maxi(0,inn.dirty-1)
	inn.last = inn.today
	inn.today = _ledger()
	inn.rev += 1
	inn.server = ""
	inn.turns = 0
	inn.special = ""
	inn.star_used = false
	inn.note = "Last night, %d served. The town is hungry again." % inn.last.covers
