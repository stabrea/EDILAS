extends RefCounted
## One shared can travels with the opening seeds. Moving or rebuilding a plot
## cannot refill it. At a riverbank use the channel before spending carried water.
const State = preload("res://core/state.gd")
const Water = preload("res://journey/waterworks.gd")
const CAN := "garden_can_full"
const EMPTY := "Bring a pail from Haven’s well or wait for rain."
enum Source { NONE, CHANNEL, CANISTER, PAIL }

static func source(s: State, plot: Vector2i) -> Source:
	for step: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		var bank := plot + step
		if "wall" not in s.blocks.get(bank,[]) and s.tile(bank).get("ground","") == "water":
			return Source.CHANNEL
	if s.flags.get(CAN,true)==true: return Source.CANISTER
	if Water.stage(s)==Water.CARRY: return Source.PAIL
	return Source.NONE

static func price(s: State, plot: Vector2i) -> String:
	match source(s,plot):
		Source.CHANNEL: return "Draw from the adjoining water."
		Source.CANISTER: return "Use one full garden can. Rain refills it."
		Source.PAIL: return "Empty your pail · %d ladlefuls" % Water.amount(s)
	return ""

static func spend(s: State, plot: Vector2i) -> bool:
	match source(s,plot):
		Source.CHANNEL: return true
		Source.CANISTER:
			s.flags[CAN]=false
			return true
		Source.PAIL:
			var pail := Water._record(s)
			s.flags[Water.LEDGER]={"step":Water.EMPTY,"day":pail.day,"rev":pail.rev+1,"ladles":0}
			s.remove_meta(Water.EVENT)
			return true
	s.notify(EMPTY)
	return false
