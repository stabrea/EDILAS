extends RefCounted

## Shops use one revision per receipt, across vendors. A stale double click
## can never buy another unit or settle yesterday's quote.
const Book = preload("res://craft/book.gd")
const Food = preload("res://craft/perishables.gd")
const Stock = preload("res://craft/stock.gd")
const State = preload("res://core/state.gd")

const CITIES := ["Haven", "Verdant Rest", "Ironhold", "Port Duskfall", "Grimwatch", "Sanctuary", "The Golden Terrace", "Ancient Greenhouse", "Dragon’s Lair", "Ocean Temple", "Hall of Moving Shadows", "Last Caravan"]
const BASE := {
	"wood":4, "stone":4, "ore":8, "iron":24, "crystal":32, "herb":8, "seed":6,
	"carrot":10, "fish":12, "berry":5, "meat":12, "hide":12, "egg":8,
	"stew":30, "trail_mix":18, "tonic":45, "fish_pie":52, "ale":30,
	"camp_fish":20, "skewer":28, "omelet":26, "feast":72, "ember_cordial":120,
	"root_glaze":22, "fern_roll":33, "fire_ribs":42, "tide_chowder":48,
	"dune_cake":43, "dusk_fillet":50, "sunrise_roast":62
}
const FOODS := Book.MEALS
const REGIONAL := ["carrot", "herb", "ore", "fish", "hide", "crystal", "iron", "herb", "ore", "fish", "hide", "crystal"]
const NAMES := ["", "Silver ", "Gold ", "Iridium ", "Mythic "]
const QUALITY := [100, 150, 200, 300, 500]
const FACTIONS := {"free":0.06, "unity":0.04, "deceit":-0.05}

static func initial() -> Dictionary:
	return {"rev":0, "volume":{}, "return":{}}

static func quality(item: String) -> int:
	return clampi(int(item.get_slice("@", 1)), 0, 4)

static func title(item: String) -> String:
	return NAMES[quality(item)] + item.get_slice("@", 0).capitalize()

static func value(item: String) -> int:
	var key := item.get_slice("@", 0)
	if not BASE.has(key) or ("@" in item and (not FOODS.has(key) or item != key+"@"+str(quality(item)) or quality(item) == 0)):
		return 0
	return roundi(float(BASE[key]) * QUALITY[quality(item)] / 100.0)

static func city(s: State) -> int:
	if s.mode == "room":
		return 0 if s.place == "shop" else -1
	if s.mode == "field":
		if s.near("martha") or s.near("shop"):
			return 0
		for i: int in CITIES.size():
			if s.near("town" + str(i)):
				return i
	return -1

static func _shelf(s: State, region: int) -> Dictionary:
	var shelf := {"seed":15, "herb":14, "berry":10, "carrot":18, "hide":15}
	if region > 0:
		shelf = {"seed":18, "herb":20, "meat":24, "tonic":80}
		var local: String = REGIONAL[region]
		shelf[local] = roundi(BASE[local] * 1.15)
		if region == 2:
			shelf.iron = 32
		elif region == 3:
			shelf.fish_pie = 75
		elif region > 3:
			shelf.stew = 50
	if int(s.social.inn.rep) >= 15:
		shelf.crystal = mini(48,shelf.get("crystal",48))
	if int(s.social.bonds.martha) >= 300:
		shelf.fish = mini(21,shelf.get("fish",21))
	return shelf

static func _discount(s: State, region: int) -> float:
	var loyal := minf(float(s.social.bonds.martha) / 10000.0, 0.1) if region == 0 else 0.0
	return clampf(s.mod("discount") + loyal + float(FACTIONS.get(s.flags.get("faction",""), 0.0)), -0.1, 0.25)

static func _max_units(item: String) -> int:
	return 8 if item in ["seed", "berry", "herb"] else 4

static func _stock(s: State, region: int, item: String) -> int:
	return _max_units(item) - int(s.social.market.volume.get(str(region) + item, 0))

static func buy_price(s: State, region: int, item: String) -> int:
	var price: int = _shelf(s, region).get(item, 0)
	if price <= 0:
		return 0
	var local_demand := _max_units(item) - _stock(s, region, item)
	var season := floori(float(s.day - 1)/7.0) % 4
	var winter := 0.15 if season == 3 and item in ["carrot", "berry", "herb"] else 0.0
	var markup := winter + clampf(local_demand * 0.04, -0.15, 0.30) - _discount(s, region)
	# A very happy merchant still pays less than the cost of the same item.
	return maxi(ceili(value(item) * 1.1), roundi(price * (1.0 + markup)))

static func sell_price(s: State, region: int, item: String) -> int:
	var demand := 0.75 if REGIONAL[region] == item else 1.0
	if region > 0 and REGIONAL[(region+1)%REGIONAL.size()] == item:
		demand = 1.25
	var surplus := clampf((_stock(s, region, item) - _max_units(item)) * 0.05, 0.0, 0.4)
	var rate := clampf(0.75 * demand * (1.0 + s.mod("sell") - surplus), 0.35, 1.05)
	return roundi(value(item) * rate)

static func _ticket(s: State, cmd: String, region: int, item: String, price: int) -> String:
	return "cash:%d:%d:%d:%s:%s:%d" % [s.day, s.social.market.rev, region, cmd, item, price]

static func panel(s: State, selling: bool) -> Dictionary:
	var region := city(s)
	if region == -1:
		return {"title":"Exchange", "body":"Visit Martha in Haven or a city trading post.", "rows":[]}
	var m: Dictionary = s.social.market
	var rows: Array = []
	var body := "%dg   ·   " % s.gold
	if selling:
		body += "Prices fall with surplus. Only the last sale can be undone."
		rows.append(s.row("back", "Browse wares"))
		for item: String in s.bag:
			if s.count(item) > 0 and value(item) > 0:
				var pay := sell_price(s, region, item)
				rows.append(s.row(_ticket(s, "sell", region, item, pay), "Sell " + title(item), "+%dg   ·   %d held" % [pay, s.count(item)], item))
	else:
		body += "Daily delivery. Scarce goods cost more."
		var discount := roundi(_discount(s, region) * 100)
		if discount != 0:
			body += "   %d%% discount." % discount if discount > 0 else "   %d%% surcharge." % -discount
		for item: String in _shelf(s, region):
			var price := buy_price(s, region, item)
			var left := _stock(s, region, item)
			var detail := "%dg   ·   %d left   ·   %d held" % [price, left, s.count(item)] if left > 0 else "Sold out"
			rows.append(s.row(_ticket(s, "buy", region, item, price), "Buy " + title(item), detail, item))
		rows.append(s.row("page:sell", "Sell goods"))
	var undo: Dictionary = m["return"]
	if undo.get("city", -1) == region:
		rows.append(s.row(_ticket(s, "undo", region, undo.item, undo.gold), "Buy back " + title(undo.item), "%dg" % undo.gold, undo.item))
	return {"title":CITIES[region] + ("   /   Sell" if selling else "   /   Market"), "body":body, "rows":rows}

static func act(s: State, parts: PackedStringArray) -> void:
	var m: Dictionary = s.social.market
	var region := city(s)
	if parts.size() != 7 or region < 0 or int(parts[1]) != s.day or int(parts[2]) != m.rev or int(parts[3]) != region:
		s.notify("That quote has expired.")
		return
	var command := parts[4]
	var item := parts[5]
	var price := int(parts[6])
	var key := str(region) + item
	var buying := command != "sell"
	if price < 1 or value(item) < 1:
		return
	match command:
		"buy":
			if _stock(s, region, item) <= 0:
				s.notify("Sold out. A new shipment arrives tomorrow.")
				return
			if price != buy_price(s, region, item):
				s.notify("The price changed. Check the new quote.")
				return
		"sell":
			if s.count(item) < 1 or price != sell_price(s, region, item):
				return
		"undo":
			if m["return"] != {"item":item, "gold":price, "city":region}:
				return
		_:
			return
	if buying and s.gold < price:
		s.notify("Short by %dg." % (price - s.gold))
		return
	# Return the actual last unit sold, including on a regular repurchase.
	# A merchant's remaining intake leaves with the next daily shipment.
	var sales: Dictionary = m.get("sale_food",{})
	var shelf: Dictionary = sales.get(region,{})
	var lots: Array = shelf.get(item,[])
	var returned: Variant = null
	if buying and not lots.is_empty():
		returned={item:[Food.portion(lots.back(),1)]}
	var sold := Food.receipt(s.day,s.flags,{item:1}) if not buying else {}
	if not Stock.trade(s,{} if buying else {item:1}, {item:1} if buying else {}, -price if buying else price,returned):
		s.notify("Make room in your pack first." if buying else "The sale could not be completed.")
		return
	if not sold.is_empty():
		var lot: Dictionary=sold[item][0]
		if not lots.is_empty() and lot.until==lots.back().until and lot.cold==lots.back().cold:
			lots.back().n+=1
		else: lots.append(lot)
		shelf[item]=lots
		sales[region]=shelf
		m.sale_food=sales
	elif returned!=null:
		lots.back().n-=1
		if lots.back().n==0: lots.pop_back()
		if lots.is_empty(): shelf.erase(item)
		if shelf.is_empty(): sales.erase(region)
		if sales.is_empty(): m.erase("sale_food")
	if not buying:
		m["return"] = {"item":item, "gold":price, "city":region}
	elif command == "undo" or m["return"].get("item", "") == item:
		m["return"] = {}
	m.volume[key] = int(m.volume.get(key, 0)) + (1 if buying else -1)
	m.rev += 1
	s.notify("%s %s   ·   %s%dg   ·   %dg left" % ["Bought" if buying else "Sold", title(item), "-" if buying else "+", price, s.gold])
	s.sound("coin")
