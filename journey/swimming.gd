extends RefCounted
## Water movement derives from the tile underfoot. No cached state to migrate
## or clear when entering a room, switching records or placing a bridge.
const State = preload("res://core/state.gd")
const FINS := "reed_fins"
const PADDLE := 1.90
const KICK := 3.20

static func open_water(s: State, p: Vector2i) -> bool:
	if s.mode != "field" or (s.blocks.has(p) and not s.blocks[p].is_empty()):
		return false
	var cell := s.tile(p)
	return cell.get("swimmable",false) and cell.get("ground","") == "water" and int(cell.region) <= s.unlocked

static func active(s: State) -> bool:
	return open_water(s,Vector2i(s.pos.round()))

static func equipped(s: State) -> bool:
	return s.count(FINS) > 0 and s.flags.get("wearing_fins",false) == true

static func wear(s: State, on: bool) -> void:
	if on and s.count(FINS) <= 0:
		s.notify("Craft reed fins by hand first.")
		return
	if on:
		s.flags.wearing_fins = true
	else:
		s.flags.erase("wearing_fins")
	s.sound("pick")
	s.notify("Reed fins on. Swim faster." if on else "Reed fins off.")

static func speed(s: State) -> float:
	return KICK if equipped(s) else PADDLE

static func entered(s: State) -> void:
	# End the shore roll instead of carrying dash speed through the pond.
	s.battle.roll = 0.0
	s.battle.dodge_buffer = 0.0
	s.battle.attack_buffer = 0.0
	if not s.flags.get("hints",true) or s.flags.get("swim_hint",false):
		return
	s.flags.swim_hint = true
	if equipped(s):
		s.notify("Swimming with reed fins")
	elif s.count(FINS) > 0:
		s.notify("Swim faster · Wear reed fins in Pack › Gear")
	else:
		s.notify("Swim faster · Craft › By hand › Reed fins")
