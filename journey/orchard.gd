extends RefCounted
## Fruit and timber are separate harvests. A single day's picked positions
## are enough, regardless of how many districts the pilgrim has explored.
const State = preload("res://core/state.gd")
const Nodes = preload("res://journey/nodes.gd")
const STAMP := "orchard_v1"
const ACTION := &"apple_pluck"
const HAVEN_TREE := Vector2i(-10,6)
const FARM := [HAVEN_TREE,Vector2i(-9,9),Vector2i(-9,-8),Vector2i(-7,-8),Vector2i(-5,-8)]
const POND := [Vector2i(7,4),Vector2i(9,8),Vector2i(8,-4),Vector2i(6,-7),Vector2i(6,-8),Vector2i(3,-8),Vector2i(0,-8)]

static func _stamp(seed_value: int,p: Vector2i,region: int) -> int:
	return hash(Vector2i(absi(hash(p)^seed_value),region)) & 0x7fffffff

static func bears(seed_value: int,p: Vector2i,region: int) -> bool:
	if region not in [0,6] or p==Vector2i(-9,4): return false
	# Match the variant in Trees.make. The two conifer forms bear no apples.
	var stamp := _stamp(seed_value,p,region)
	if region==0 and stamp%7 in [1,4]: return false
	if (stamp>>9)%4==0: return true
	# Reserve the first deciduous tree on each side of the village. A
	# seed that puts a fir by the farmhouse can still yield fruit nearby.
	if p not in FARM and p not in POND: return false
	for other: Vector2i in FARM if p in FARM else POND:
		if p==other: return true
		if _stamp(seed_value,other,region)%7 not in [1,4]: return false
	return false

static func ripe(s: State,p: Vector2i) -> bool:
	if s.mode!="field" or Nodes.depleted(s,p): return false
	var tile := s.tile(p)
	var region := int(tile.get("region",0))
	if tile.get("object","")!="tree" or region>s.unlocked or not bears(s.seed_value,p,region):
		return false
	var book: Variant = s.flags.get(STAMP)
	if book is Dictionary and book.get("day")==s.day:
		var picked: Variant = book.get("picked")
		return picked is Dictionary and not picked.has(p)
	return true

static func pluck(s: State,p: Vector2i) -> String:
	if s.hp<=0 or not ripe(s,p) or s.pos.distance_squared_to(Vector2(p))>4.41:
		s.notify("Find a ripe apple tree within reach.")
		return ""
	if s.has_meta(&"timber_action") or s.battle.get("swing",0.0)>0 or s.battle.get("roll",0.0)>0:
		s.notify("Finish your move first.")
		return ""
	var origin := Vector2i(s.pos.round())
	for step: int in range(1,10):
		var q := Vector2i(s.pos.lerp(Vector2(p),step*0.1).round())
		if q!=origin and q!=p and s.blocked(q):
			s.notify("Reach the branch from the other side.")
			return ""
	if not s.trade({},{"apple":3}):
		s.notify("Make room for three apples.")
		return ""
	var book: Variant = s.flags.get(STAMP)
	if book is not Dictionary or book.get("day")!=s.day:
		book = {"day":s.day,"picked":{}}
		s.flags[STAMP] = book
	book.picked[p] = true
	s.facing = s.pos.direction_to(Vector2(p))
	s.set_meta(ACTION,{"p":p,"at":s.elapsed,"day":s.day})
	s.sound("pick")
	s.notify("+3 apples  ·  Ripe again tomorrow.")
	return ""
