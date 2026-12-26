extends RefCounted
## Per-copy equipment metadata. Quantities remain in the existing containers.
const State = preload("res://core/state.gd")
const WEAPONS := ["sword","bow","hammer","staff","spear","dagger","axe","crossbow","wand","shield","throwing","whip","claws","scythe","gun","fists","totem","dual"]
const ARMOR := ["hide_coat","chain_mail","veil_cloak"]
const AFFIXES := ["plain","keen","sturdy"]
const MAX_DURABILITY := 100

static func base(kind: String) -> String:
	return kind.get_slice("@",0)

static func is_gear(kind: String) -> bool:
	return base(kind) in WEAPONS or base(kind) in ARMOR

static func _same(a: Variant, b: Variant) -> bool:
	return typeof(a) == typeof(b) and a == b

static func _sort_keys(a: Variant, b: Variant) -> bool:
	return "%d:%s" % [typeof(a),str(a)] < "%d:%s" % [typeof(b),str(b)]

static func _new(reg: Dictionary, kind: String, location: Variant, seed: int, legacy: bool, owner: String = "bag") -> void:
	var serial := int(reg.next)
	reg.next = serial + 1
	var id := "g%d" % serial
	var roll := absi(hash([seed,serial,kind])) % 100
	var affix := "plain"
	if not legacy and base(kind) in WEAPONS and roll < 6:
		affix = "keen"
	elif not legacy and base(kind) in WEAPONS and roll < 12:
		affix = "sturdy"
	reg.instances[id] = {"id":id,"kind":kind,"durability":MAX_DURABILITY,"affix":affix,"location":location,"wear_phase":0,"owner":owner}

static func migrate(s: State) -> void:
	if s.craft.has("gear"):
		return
	var reg := {"version":1,"next":1,"instances":{},"equipped_weapon":"","equipped_armor":""}
	var kinds: Array = s.bag.keys()
	kinds.sort()
	for kind: String in kinds:
		if is_gear(kind):
			for n: int in int(s.bag[kind]):
				_new(reg,kind,"bag",s.seed_value,true)
	var chests: Dictionary = s.craft.get("chests",{})
	var keys: Array = chests.keys()
	keys.sort_custom(_sort_keys)
	for location: Variant in keys:
		var stock: Dictionary = chests[location]
		kinds = stock.keys()
		kinds.sort()
		for kind: String in kinds:
			if is_gear(kind):
				for n: int in int(stock[kind]):
					_new(reg,kind,location,s.seed_value,true,"chest")
	for id: String in reg.instances:
		var item: Dictionary = reg.instances[id]
		if item.owner != "bag":
			continue
		if reg.equipped_weapon == "" and base(item.kind) == s.weapon:
			reg.equipped_weapon = id
		if reg.equipped_armor == "" and base(item.kind) == base(str(s.craft.get("armor",""))):
			reg.equipped_armor = id
	s.craft.gear = reg

static func items(s: State, location: Variant, kind: String = "", owner: String = "") -> Array:
	var result: Array = []
	var reg: Dictionary = s.craft.get("gear",{})
	var selected_owner := owner if owner != "" else ("bag" if _same(location,"bag") else "chest")
	for id: String in reg.get("instances",{}):
		var item: Dictionary = reg.instances[id]
		if item.owner == selected_owner and _same(item.location,location) and (kind == "" or item.kind == kind):
			result.append(item)
	return result

static func label(item: Dictionary) -> String:
	var prefix := "" if item.affix == "plain" else str(item.affix).capitalize() + " "
	return "%s%s · %d/100" % [prefix,str(item.kind).capitalize(),item.durability]

static func valid_snapshot(craft: Dictionary, bag: Dictionary, weapon: String) -> bool:
	if not craft.has("gear"):
		return true
	var reg: Variant = craft.gear
	if not reg is Dictionary or reg.size() != 5:
		return false
	if reg.get("version") != 1 or typeof(reg.get("next")) != TYPE_INT or reg.next < 1 or reg.next > 1000000000:
		return false
	if not reg.get("instances") is Dictionary or not reg.get("equipped_weapon") is String or not reg.get("equipped_armor") is String:
		return false
	var chests: Variant = craft.get("chests")
	if not chests is Dictionary:
		return false
	var expected_bag: Dictionary = {}
	var actual_bag: Dictionary = {}
	var expected_chests: Dictionary = {}
	var actual_chests: Dictionary = {}
	for kind: Variant in bag:
		if kind is String and is_gear(kind):
			if typeof(bag[kind]) != TYPE_INT or bag[kind] < 1:
				return false
			expected_bag[kind] = bag[kind]
	for loc: Variant in chests:
		if typeof(loc) not in [TYPE_INT,TYPE_STRING,TYPE_STRING_NAME,TYPE_VECTOR2I,TYPE_VECTOR2] or not chests[loc] is Dictionary:
			return false
		expected_chests[loc] = {}
		actual_chests[loc] = {}
		for kind: Variant in chests[loc]:
			if kind is String and is_gear(kind):
				if typeof(chests[loc][kind]) != TYPE_INT or chests[loc][kind] < 1:
					return false
				expected_chests[loc][kind] = chests[loc][kind]
	for id: Variant in reg.instances:
		if not id is String or not id.begins_with("g") or not id.substr(1).is_valid_int() or int(id.substr(1)) < 1 or int(id.substr(1)) >= reg.next or id != "g%d" % int(id.substr(1)):
			return false
		var item: Variant = reg.instances[id]
		if not item is Dictionary or item.size() != 7 or item.get("id") != id:
			return false
		var kind: Variant = item.get("kind")
		var loc: Variant = item.get("location")
		if not kind is String or not is_gear(kind) or item.get("owner") not in ["bag","chest"]:
			return false
		if typeof(item.get("durability")) != TYPE_INT or item.durability < 0 or item.durability > MAX_DURABILITY or item.get("affix") not in AFFIXES or typeof(item.get("wear_phase")) != TYPE_INT or item.wear_phase not in [0,1]:
			return false
		if item.owner == "bag":
			if not _same(loc,"bag"):
				return false
			actual_bag[kind] = int(actual_bag.get(kind,0)) + 1
		else:
			if not actual_chests.has(loc):
				return false
			actual_chests[loc][kind] = int(actual_chests[loc].get(kind,0)) + 1
	if actual_bag != expected_bag or actual_chests != expected_chests:
		return false
	for pair: Array in [[reg.equipped_weapon,weapon,WEAPONS],[reg.equipped_armor,craft.get("armor",""),ARMOR]]:
		var id: String = pair[0]
		if id.is_empty():
			for kind: String in expected_bag:
				if base(kind) == base(str(pair[1])) and base(kind) in pair[2]:
					return false
			continue
		if not reg.instances.has(id):
			return false
		var item: Dictionary = reg.instances[id]
		if item.owner != "bag" or base(item.kind) not in pair[2] or base(item.kind) != base(str(pair[1])):
			return false
	return true

# Returns a replacement registry or null when an equipped item would be consumed.
# An absent registry means a legacy/test state whose normal behavior is retained.
static func plan_trade(s: State, cost: Dictionary, gain: Dictionary) -> Variant:
	if not s.craft.has("gear"):
		return {}
	if not valid_snapshot(s.craft,s.bag,s.weapon):
		return null
	var reg: Dictionary = s.craft.gear.duplicate(true)
	for kind: Variant in cost:
		if not is_gear(str(kind)):
			continue
		var need := int(cost[kind])
		for id: String in reg.instances.keys():
			var item: Dictionary = reg.instances[id]
			if item.owner == "bag" and item.kind == kind and id not in [reg.equipped_weapon,reg.equipped_armor]:
				reg.instances.erase(id)
				need -= 1
				if need == 0:
					break
		if need != 0:
			return null
	for kind: Variant in gain:
		if is_gear(str(kind)):
			if int(reg.next) + int(gain[kind]) > 1000000000:
				return null
			for n: int in int(gain[kind]):
				var new_id := "g%d" % int(reg.next)
				_new(reg,str(kind),"bag",s.seed_value,false)
				if reg.equipped_weapon == "" and base(str(kind)) == s.weapon:
					reg.equipped_weapon = new_id
				if reg.equipped_armor == "" and base(str(kind)) == base(str(s.craft.get("armor",""))):
					reg.equipped_armor = new_id
	return reg

static func equip(s: State, id: String) -> bool:
	var reg: Dictionary = s.craft.get("gear",{})
	if not reg.get("instances",{}).has(id):
		return false
	var item: Dictionary = reg.instances[id]
	if item.owner != "bag":
		return false
	if base(item.kind) in WEAPONS:
		# On returning to a style, equip the same physical blade. Also
		# remember an equipped copy from a save made before this option.
		var preferred: Variant = s.flags.get("weapon_copies",{})
		if not preferred is Dictionary:
			preferred = {}
		var prior: Dictionary = reg.instances.get(reg.equipped_weapon,{})
		if not prior.is_empty() and prior.owner == "bag":
			preferred[base(prior.kind)] = prior.id
		reg.equipped_weapon = id
		s.weapon = base(item.kind)
		preferred[s.weapon] = id
		s.flags.weapon_copies = preferred
	elif base(item.kind) in ARMOR:
		reg.equipped_armor = id
		s.craft.armor = item.kind
	else:
		return false
	return true

static func unequip_armor(s: State, id: String) -> bool:
	var reg: Dictionary = s.craft.get("gear",{})
	if id.is_empty() or reg.get("equipped_armor","") != id:
		return false
	reg.equipped_armor = ""
	s.craft.armor = ""
	return true

static func select_weapon(s: State, kind: String) -> bool:
	var reg: Dictionary = s.craft.get("gear",{})
	var current: String = reg.get("equipped_weapon","")
	if reg.get("instances",{}).has(current):
		var item: Dictionary = reg.instances[current]
		if item.owner == "bag" and base(item.kind) == kind:
			s.weapon = kind
			return true
	var preferred: Variant = s.flags.get("weapon_copies",{})
	if preferred is Dictionary and preferred.get(kind) is String:
		var chosen: Dictionary = reg.get("instances",{}).get(preferred[kind],{})
		if not chosen.is_empty() and chosen.owner == "bag" and base(chosen.kind) == kind:
			return equip(s,chosen.id)
	for item: Dictionary in items(s,"bag"):
		if base(item.kind) == kind:
			return equip(s,item.id)
	# Legacy compatibility and pre-existing empty-handed fallback.
	s.weapon = kind
	if reg.has("equipped_weapon"):
		reg.equipped_weapon = ""
	return false

static func weapon_multiplier(s: State) -> float:
	var reg: Dictionary = s.craft.get("gear",{})
	var item: Dictionary = reg.get("instances",{}).get(reg.get("equipped_weapon",""),{})
	if item.is_empty() or base(item.kind) != s.weapon:
		return 1.0
	var condition := 0.6 if int(item.durability) == 0 else 1.0
	return condition * (1.12 if item.affix == "keen" else 1.0)

static func wear_weapon(s: State) -> void:
	var reg: Dictionary = s.craft.get("gear",{})
	var item: Dictionary = reg.get("instances",{}).get(reg.get("equipped_weapon",""),{})
	if item.is_empty() or base(item.kind) != s.weapon:
		return
	# Sturdy equipment loses condition on alternating accepted attacks.
	if item.affix == "sturdy":
		item.wear_phase = 1 - item.wear_phase
		if item.wear_phase == 1:
			return
	item.durability = maxi(0,int(item.durability)-1)

static func repair_cost(s: State, id: String) -> Dictionary:
	var reg: Dictionary = s.craft.get("gear",{})
	var item: Dictionary = reg.get("instances",{}).get(id,{})
	if item.is_empty() or item.owner != "bag" or int(item.durability) >= MAX_DURABILITY:
		return {}
	return {"iron":ceili(float(MAX_DURABILITY-int(item.durability))/20.0)}

static func repair(s: State, id: String) -> bool:
	var cost := repair_cost(s,id)
	if cost.is_empty() or not s.trade(cost,{}):
		return false
	s.craft.gear.instances[id].durability = MAX_DURABILITY
	return true

static func transfer(s: State, chest_key: Variant, put: bool, id: String) -> bool:
	var reg: Dictionary = s.craft.get("gear",{})
	var chests: Dictionary = s.craft.get("chests",{})
	if not valid_snapshot(s.craft,s.bag,s.weapon) or not chests.has(chest_key) or not reg.get("instances",{}).has(id):
		return false
	if id in [reg.equipped_weapon,reg.equipped_armor]:
		return false
	var item: Dictionary = reg.instances[id]
	var source: Variant = "bag" if put else chest_key
	var destination: Variant = chest_key if put else "bag"
	if item.owner != ("bag" if put else "chest") or not _same(item.location,source):
		return false
	var src: Dictionary = s.bag if put else chests[chest_key]
	var dst: Dictionary = chests[chest_key] if put else s.bag
	var capacity := 27 if put else 36
	var count := 0
	for kind: String in dst:
		count += int(dst[kind]) if is_gear(kind) else ceili(float(dst[kind])/99.0)
	if count >= capacity or int(src.get(item.kind,0)) < 1:
		return false
	src[item.kind] -= 1
	if src[item.kind] == 0:
		src.erase(item.kind)
	dst[item.kind] = int(dst.get(item.kind,0)) + 1
	item.location = destination
	item.owner = "chest" if put else "bag"
	if not put:
		if reg.equipped_weapon == "" and base(item.kind) == s.weapon:
			reg.equipped_weapon = id
		if reg.equipped_armor == "" and base(item.kind) == base(str(s.craft.get("armor",""))):
			reg.equipped_armor = id
	return true
