extends RefCounted

## Patterns belong to the smith. A pattern applies to the equipped style,
## including after replacing the physical weapon. Runes are bound one per style.
const State = preload("res://core/state.gd")
const Stock = preload("res://craft/stock.gd")
const Works = preload("res://craft/workshop.gd")
const Book = preload("res://craft/book.gd")
const Gear = preload("res://craft/gear.gd")
const RUNES := {
	"quarry":["Quarry", {"armor":2.0}],
	"squall":["Squall", {"speed":0.08}],
	"cinder":["Cinder", {"damage":2.0}],
	"reed":["Reed", {"stamina":4.0}],
	"mist":["Mist", {"resistance":0.15}]
}
# A pattern belongs to a style, just like tempering. It never changes item counts.
# Switching styles or loading an older save leaves the absent choice neutral.
const SPECIALTIES := {
	"force":["Force", 0.15, 1.20, "+15% power, +20% attack stamina"],
	"efficient":["Efficient", -0.10, 0.75, "-10% power, -25% attack stamina"],
}
const SPECIALTY_COST := {"iron":2, "leather":1}
const OIL := {"item":"sword_oil","left":180.0,"effects":{"damage":3.0}}
const REFINEMENTS := [
	{"iron":1, "leather":1},
	{"iron":2, "leather":1, "crystal":2},
	{"iron":3, "leather":2, "crystal":3, "essence":2}
]

static func level(s: State) -> int:
	return int(s.craft.get("patterns", {}).get(s.weapon, 0))

static func rune(s: State) -> String:
	return s.craft.get("runes", {}).get(s.weapon, "")

static func specialty_for(s: State, weapon: String) -> String:
	var patterns: Variant = s.craft.get("specialties", {})
	if patterns is not Dictionary:
		return ""
	var selected: Variant = patterns.get(weapon, "")
	return str(selected) if selected is String and SPECIALTIES.has(selected) else ""

static func specialty(s: State) -> String:
	return specialty_for(s, s.weapon)

static func effort_for(s: State, weapon: String) -> float:
	var selected := specialty_for(s, weapon)
	return float(SPECIALTIES[selected][2]) if selected != "" else 1.0

static func effort(s: State) -> float:
	return effort_for(s, s.weapon)

static func bonus(s: State, key: String) -> float:
	var value := float(level(s)) if key == "damage" else 0.0
	var selected := specialty(s)
	if key == "power" and selected != "":
		value += float(SPECIALTIES[selected][1])
	var etched := rune(s)
	if RUNES.has(etched):
		value += float(RUNES[etched][1].get(key, 0.0))
	return value

static func caption(s: State) -> String:
	var glyph := rune(s)
	var label := Stock.title(s.weapon) + "   ·   Pattern %d/3" % level(s)
	var selected := specialty(s)
	if selected != "":
		label += "   ·   " + SPECIALTIES[selected][0]
	if glyph != "":
		label += "   ·   " + RUNES[glyph][0] + " rune"
	return label

static func menu(s: State, kind: String, suffix: String) -> Array:
	var rows: Array = []
	if kind == "anvil":
		for item: Dictionary in Gear.items(s, "bag"):
			var cost: Dictionary = Gear.repair_cost(s, str(item.id))
			if cost.is_empty():
				continue
			var repair_cmd := "repair:%s:%d" % [str(item.id), s.craft.serial] + suffix
			rows.append(s.row(repair_cmd, "Repair " + Gear.label(item), Stock.list(cost) + "   ·   Restores to 100%", str(item.kind)))
		var rank := level(s)
		if rank >= 1:
			for key: String in SPECIALTIES:
				if key == specialty(s):
					continue
				var cmd := "specialize:%s:%d:%s" % [s.weapon,s.craft.serial,key] + suffix
				var hint: String = str(SPECIALTIES[key][3]) + "   ·   " + Stock.list(SPECIALTY_COST)
				rows.append(s.row(cmd, "Set " + SPECIALTIES[key][0] + " pattern", hint, "anvil"))
		if rank < REFINEMENTS.size():
			var label := "Temper " + Stock.title(s.weapon) + "   ·   +1 damage"
			var next_bill: Dictionary = REFINEMENTS[rank]
			var cmd := "temper:%s:%d" % [s.weapon, s.craft.serial] + suffix
			rows.append(s.row(cmd, label, Stock.list(next_bill), "anvil"))
		else:
			rows.append(s.row("go:combat:gear","Pattern complete","This style adds 3 damage. Switch weapons to temper another.",s.weapon))
	elif kind == "arcane":
		for key: String in RUNES:
			if rune(s) == key:
				continue
			var cmd := "etch:%s:%d:%s" % [s.weapon, s.craft.serial, key] + suffix
			var hint := "Spend 1 rune   ·   " + Works.describe(RUNES[key][1])
			rows.append(s.row(cmd, "Bind " + RUNES[key][0], hint, "rune"))
	return rows

static func forge(s: State, kind: String, weapon: String, token: int, requested: Variant, key: String = "") -> bool:
	if token != s.craft.serial or weapon != s.weapon or not s.count(weapon):
		s.notify("Check which weapon you are carrying.")
		return false
	if kind not in ["arcane", "anvil"] or Works.station_key(s, kind, requested) == null:
		s.notify("Visit the station first.")
		return false
	if kind == "anvil":
		var rank := level(s)
		if rank >= REFINEMENTS.size() or not s.trade(REFINEMENTS[rank], {}):
			s.notify("Check materials. Make leather on the loom.")
			return false
		s.craft.get_or_add("patterns", {})[weapon] = rank + 1
	else:
		if not RUNES.has(key) or key == rune(s) or not s.trade({"rune":1}, {}):
			s.notify("Craft a rune or choose a new inscription.")
			return false
		s.craft.get_or_add("runes", {})[weapon] = key
	s.craft.serial += 1
	s.sound("craft")
	s.notify(caption(s))
	s.award("crafting", 10)
	return true

static func specialize(s: State, weapon: String, token: int, key: String, requested: Variant) -> bool:
	if token != s.craft.serial or weapon != s.weapon or s.count(weapon) < 1:
		s.notify("Check which weapon you are carrying.")
		return false
	if Works.station_key(s, "anvil", requested) == null:
		s.notify("Visit an anvil first.")
		return false
	if level(s) < 1 or not SPECIALTIES.has(key) or key == specialty(s):
		s.notify("Temper this style first, then choose a different pattern.")
		return false
	if s.craft.has("specialties") and s.craft.specialties is not Dictionary:
		s.notify("This pattern record cannot be changed.")
		return false
	if not s.trade(SPECIALTY_COST, {}):
		s.notify("Need 2 iron and 1 leather.")
		return false
	s.craft.get_or_add("specialties", {})[weapon] = key
	s.craft.serial += 1
	s.sound("craft")
	s.notify(caption(s))
	s.award("crafting", 10)
	return true

static func table(s: State, p: Vector2i) -> Dictionary:
	var rows: Array = []
	var body := "A table near the Rusty Tankard makes guests feel at home. Bring a companion to share a meal."
	if s.craft.get("supper_day",0) == s.day:
		body = "You broke bread together today. Another meal tomorrow."
	elif not s.companion.is_empty():
		body = "Share a serving with %s for +2 damage and +2 stamina/s for 240s. Once per day, separate from food." % s.companion.capitalize()
		for item: String in s.bag:
			if Book.MEALS.has(Stock.base(item)):
				var cmd := "share:%d:%d:%s" % [p.x,p.y,item]
				rows.append(s.row(cmd, "Share " + Stock.title(item),"One serving from your pack",item))
	rows.append(s.row("go:craft:recipes","Prepare a meal"))
	return {"title":"A place at the table","body":body,"rows":rows}

static func share(s: State, p: Vector2i, item: String) -> bool:
	if not Works.nearby(s, p) or "table" not in s.blocks.get(p, []) or s.companion.is_empty():
		return false
	if s.craft.get("supper_day",0) == s.day or not Book.MEALS.has(Stock.base(item)):
		return false
	if not s.trade({item:1}, {}):
		return false
	s.craft.supper_day = s.day
	s.craft.buffs.Company = {"item":"shared_supper", "left":240.0, "effects":{"damage":2.0, "stamina":2.0}}
	s.sound("eat")
	s.notify("%s stayed for seconds." % s.companion.capitalize())
	s.award("social", 15)
	return true

static func oil(s: State) -> bool:
	if s.craft.buffs.has("Edge") or not s.trade({"sword_oil":1}, {}):
		s.notify("Check your oil. An active coating lasts until it wears off.")
		return false
	s.craft.buffs.Edge = OIL.duplicate(true)
	s.sound("pour")
	s.notify("Oiled your kit. +3 damage for 180s.")
	return true
