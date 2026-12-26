extends RefCounted

# One durable claim per physical node and growth interval. The projected tile
# and current camera never enter a claim key or the quality roll.
const Space = preload("res://combat/space.gd")
const State = preload("res://core/state.gd")
const NODES := {
	# stamina, regrowth days, skill, sound
	"tree":[8, 3, "foraging", "chop"],
	"ore":[10, 2, "mining", "mine"],
	"herb":[3, 1, "foraging", "pick"],
	"mushroom":[3, 1, "foraging", "pick"],
	"bush":[4, 2, "foraging", "pick"],
	"fish":[6, 1, "fishing", "fish"]
}
const REACH := 2.5
const HAUL := &"harvest_visuals"

# The receipt is strictly transient. The transaction has already succeeded,
# so closing the game before the animation ends cannot cost or duplicate loot.
static func receipt(s: State, p: Vector2i, source: String, goods: Dictionary) -> void:
	if source=="fish":
		return # The fishing rod already lifts the catch.
	var events: Array = s.get_meta(HAUL,[])
	if events.size()>=3:
		events.pop_front()
	# Capture the physical direction at contact, before the character
	# can turn, the camera can orbit or the last timber frame can expire.
	var direction:=s.pos.direction_to(Vector2(p))
	var cut:Dictionary=s.get_meta(&"timber_action",{})
	var felling:bool=source=="tree" and cut.get("p")==p and cut.get("direction") is Vector2
	if felling:direction=cut.direction
	if direction.is_zero_approx():direction=Vector2.DOWN
	events.append({"p":p,"kind":source,"items":goods.duplicate(),"time":s.elapsed,
		"direction":direction.normalized(),"felling":felling,
		"mode":s.mode,"place":s.place,"floor":s.floor_no,"day":s.day})
	s.set_meta(HAUL,events)

static func key(s: State, p: Vector2i) -> Variant:
	if s.mode == "field":
		return p
	if s.place == "rift":
		return "rift:%d:%d:%d:%d" % [s.flags.get("rift_tier",1),s.floor_no,p.x,p.y]
	return "%s:%d:%d:%d" % [s.place, s.floor_no, p.x, p.y]

static func store(s: State) -> Dictionary:
	if s.mode == "shadow_field":
		return s.flags.beyond.shadow_world.depleted
	return s.depleted

static func depleted(s: State, p: Vector2i) -> bool:
	return int(store(s).get(key(s,p), 0)) > s.day

static func dawn(s: State) -> void:
	# Regrowing an outcrop during a midnight crossing must not trap
	# the player, even if the body straddles tile boundaries.
	if s.mode in ["field", "shadow_field", "dungeon"]:
		var a := Vector2i((s.pos - Space.FOOT).round())
		var b := Vector2i((s.pos + Space.FOOT).round())
		for x: int in range(a.x,b.x+1):
			for y: int in range(a.y,b.y+1):
				var p := Vector2i(x,y)
				var stamp: Variant = key(s,p)
				if store(s).has(stamp) and s.tile(p).get("solid",false) and s.tile(p).get("object","") in ["tree", "ore", "bush"]:
					store(s)[stamp] = maxi(s.day + 1, store(s)[stamp])
	var stores: Array[Dictionary] = [s.depleted]
	var branch: Dictionary = s.flags.get("beyond", {}).get("shadow_world", {})
	if branch.get("depleted") is Dictionary:
		stores.append(branch.depleted)
	for records: Dictionary in stores:
		for stamp: Variant in records.keys():
			if int(records[stamp]) <= s.day:
				records.erase(stamp)

static func error(s: State, p: Vector2i, id: String) -> String:
	if not NODES.has(id) or s.mode not in ["field", "shadow_field", "dungeon"] or s.hp <= 0.0:
		return "There is nothing to take here."
	if s.pos.distance_to(Vector2(p)) > REACH:
		return "Step closer to gather."
	var tile := s.tile(p)
	if tile.get("object", "") != id or int(tile.get("region", s.region)) > s.unlocked:
		return "That resource is beyond your reach."
	# Reach can cross one intermediate tile. Casting across open water is
	# intentional, gathering through a wall or another resource is not.
	var start := Vector2i(s.pos.round())
	for step: int in range(1,10):
		var q := Vector2i(s.pos.lerp(Vector2(p),step * 0.1).round())
		if q == p or q == start:
			continue
		if s.blocked(q) and not (id == "fish" and s.tile(q).get("ground","") == "water"):
			return "Something blocks the way. Try the other side."
	if depleted(s, p):
		return "Return on day %d." % store(s)[key(s,p)]
	if s.stamina < float(NODES[id][0]):
		return "Rest a moment. You need %d stamina." % NODES[id][0]
	return ""

static func roll(s: State, p: Vector2i, salt: String) -> int:
	# Only local site, seed and day affect the haul. No global RNG consumed.
	return ("%d/%d/%s/%s" % [s.seed_value, s.day, str(key(s,p)), salt]).hash() & 0x7fffffff

static func harvest(s: State, p: Vector2i, id: String) -> Dictionary:
	var extra := clampi(int(s.mod("yield")), 0, 8)
	var luck := roll(s,p,id)
	var region := int(s.tile(p).get("region",s.region))
	var loot: Dictionary = {}
	match id:
		"tree":
			loot["wood"] = 3 + extra + (luck % 2)
			if region == 6 or (region == 1 and luck % 4 == 0):
				loot["essence"] = 1
		"ore":
			# The pick changes only ore, once per outcrop. Keep broad
			# gathering bonuses available to every profession.
			loot["ore"] = 2 + mini(8,extra + int(s.count("prospector_pick") > 0))
			loot["stone"] = 2
			if s.mode == "dungeon" or region >= 2 or luck % 5 == 0:
				loot["crystal"] = 1
			if region == 2:
				loot["ore"] += 2
			if region == 4 and (s.minute % 30) < 10:
				loot["crystal"] = 2
			if region == 5:
				loot["essence"] = 1
		"bush":
			loot["berry"] = 3 + extra
			if luck % 3 == 0:
				loot["seed"] = 1
		"herb", "mushroom":
			loot["herb"] = 2 + extra + int(region == 1)
			if id == "mushroom" and (region == 5 or luck % 4 == 0):
				loot["essence"] = 1
	if s.mode == "shadow_field" and not loot.is_empty():
		loot["essence"] = int(loot.get("essence",0)) + 1
	if not loot.is_empty() and region in [1,2,3,4,5] and surge(s.day):
		loot["crystal"] = int(loot.get("crystal", 0)) + 1
	return loot

static func surge(number: int) -> bool:
	return (number - 1) % 28 >= 25

static func collect(s: State, p: Vector2i, id: String, loot: Dictionary, xp: int, intro: String = "") -> bool:
	# Validate again at acceptance, especially after turn-based fishing.
	var reason := error(s,p,id)
	if not reason.is_empty():
		s.notify(reason)
		return false
	if loot.is_empty() or not s.trade({}, loot):
		s.notify("Make room in your pack. Nothing was taken.")
		return false
	var rule: Array = NODES[id]
	store(s)[key(s,p)] = s.day + int(rule[1])
	s.stamina -= float(rule[0])
	s.flags.gather_at = s.elapsed
	receipt(s,p,id,loot)
	s.sound(rule[3])
	var parts := PackedStringArray()
	for item: String in loot:
		parts.append("+%d %s" % [loot[item], item.capitalize()])
	s.notify(intro + "   ".join(parts))
	s.award(rule[2], xp)
	return true
