extends RefCounted
## The first caches introduce home materials alongside the original provisions.
## Old records without mine_ruleset keep the original, unmodified rewards.
const State = preload("res://core/state.gd")

static func additions(s: State) -> Dictionary:
	if s.mode != "dungeon" or s.place != "dungeon0" or int(s.flags.get("mine_ruleset",0)) != 1:
		return {}
	match s.floor_no:
		1: return {"wood":2}
		2: return {"wood":1,"stone":1}
		3: return {"stone":2}
	return {}

static func note(s: State) -> String:
	if additions(s).is_empty():
		return ""
	match s.floor_no:
		1: return "  ·  2 wood for a garden at home"
		2: return "  ·  wood and stone for a lantern"
		3: return "  ·  2 stone toward a furnace"
	return ""
