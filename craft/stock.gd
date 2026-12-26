extends RefCounted

# Quantities belong to one canonical identity, including any quality suffix.
# A dictionary may hold multiple stacks. Count occupied slots after all debits.
const State = preload("res://core/state.gd")
const Food = preload("res://craft/perishables.gd")
const Gear = preload("res://craft/gear.gd")
const CAPACITY := 36
const CHEST := 27
const WEAPONS := [
	"sword", "bow", "hammer", "staff", "spear", "dagger",
	"axe", "crossbow", "wand", "shield", "throwing", "whip",
	"claws", "scythe", "gun", "fists", "totem", "dual"
]
const NAMES := {"throwing":"Throwing blades","fists":"Fist wraps","dual":"Paired blades","coil":"Quarry coil"}
const ARMOR := ["hide_coat", "chain_mail", "veil_cloak"]
const QUALITY := ["", "Silver ", "Gold ", "Iridium ", "Mythic "]
const POWER := [1.0, 1.25, 1.5, 2.0, 3.0]

static func base(id: String) -> String:
	return id.get_slice("@", 0)

static func grade(id: String) -> int:
	return clampi(int(id.get_slice("@", 1)), 0, QUALITY.size() - 1)

static func title(id: String) -> String:
	return str(QUALITY[grade(id)]) + str(NAMES.get(base(id), base(id).capitalize()))

static func list(items: Dictionary) -> String:
	var parts := PackedStringArray()
	for id: String in items:
		parts.append("%d %s" % [items[id], title(id)])
	return ", ".join(parts)

static func limit(id: String) -> int:
	var item := base(id)
	return 1 if item in WEAPONS or item in ARMOR else 99

static func slots(items: Dictionary) -> int:
	var total := 0
	for id: String in items:
		total += ceili(float(items[id]) / float(limit(id)))
	return total

static func room(items: Dictionary, id: String, capacity: int) -> int:
	var remainder := int(items.get(id, 0)) % limit(id)
	var free := (capacity - slots(items)) * limit(id)
	if remainder > 0:
		free += limit(id) - remainder
	return maxi(free, 0)

static func valid_amount(n: Variant) -> bool:
	return typeof(n) == TYPE_INT and n >= 1 and n <= 999999

# Build an affordable exact bill from repeated rows. An empty result signals
# malformed or excessively large input. No rounding of quantities is allowed.
static func bill(rows: Array, batch: Variant) -> Dictionary:
	if not valid_amount(batch) or batch > 99:
		return {}
	var cost: Dictionary = {}
	for row: Array in rows:
		if row.size() != 2 or typeof(row[0]) != TYPE_STRING or row[0] == "" or not valid_amount(row[1]):
			return {}
		var amount: int = int(cost.get(row[0], 0)) + int(row[1]) * int(batch)
		if not valid_amount(amount):
			return {}
		cost[row[0]] = amount
	return cost

# Empty string means success. No container, gold or equipment mutation on
# failure. Dry runs use the very same code as commits.
static func change(items: Dictionary, cost: Dictionary, gain: Dictionary, capacity: int, commit: bool = true) -> String:
	var next := items.duplicate()
	for set_of_items: Dictionary in [cost, gain]:
		for key: Variant in set_of_items:
			if typeof(key) not in [TYPE_STRING, TYPE_STRING_NAME] or str(key).is_empty() or not valid_amount(set_of_items[key]):
				return "Invalid item or quantity."
	for key: Variant in cost:
		var id := String(key)
		var remain := int(next.get(id, 0)) - int(cost[id])
		if remain < 0:
			return "Need %d more %s." % [-remain, title(id)]
		if remain == 0:
			next.erase(id)
		else:
			next[id] = remain
	for key: Variant in gain:
		var id := String(key)
		next[id] = int(next.get(id, 0)) + int(gain[id])
	if not gain.is_empty() and slots(next) > capacity:
		return "No room for the full batch. Store something in a chest."
	if commit:
		items.assign(next)
	return ""

static func trade(s: State, cost: Dictionary, gain: Dictionary, gold_delta: int = 0, returned: Variant = null) -> bool:
	if gold_delta < -s.gold or gold_delta > 2147483647 - s.gold:
		return false
	if not change(s.bag, cost, gain, CAPACITY, false).is_empty():
		return false
	var registry: Variant = Gear.plan_trade(s, cost, gain)
	if registry == null:
		return false
	change(s.bag, cost, gain, CAPACITY)
	Food.debit(s.flags,cost)
	Food.credit(s.flags,Food.receipt(s.day,{},gain) if returned==null else returned)
	if not registry.is_empty():
		s.craft.gear = registry
	s.gold += gold_delta
	return true

static func move(src: Dictionary, dst: Dictionary, id: String, n: int, capacity: int) -> bool:
	if not valid_amount(n) or is_same(src, dst) or int(src.get(id, 0)) < n:
		return false
	if room(dst, id, capacity) < n:
		return false
	var left := int(src[id]) - n
	if left == 0:
		src.erase(id)
	else:
		src[id] = left
	dst[id] = int(dst.get(id, 0)) + n
	return true
