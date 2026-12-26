extends RefCounted
## One paid load at a time. A meal stays at the counter until collected.
## This clock includes sleep and travel. Rendering never settles a delivery.
const State = preload("res://core/state.gd")
const KEY := "tankard_wood"
const BENCH := Vector2(-4,4)
const SET_DOWN := 11.0
const SOUTH_SET_DOWN := 26.0

# Order time stays in world minutes, including sleep, travel and reloads.
static func arrival(s: State) -> float:
	return SOUTH_SET_DOWN if s.flags.get("southbank",false)==true else SET_DOWN

static func now(s: State) -> float:
	return s.day*1440.0 + s.minute + s.clock

static func ticket(s: State) -> Dictionary:
	var raw: Variant = s.flags.get(KEY)
	if raw is not Dictionary or raw.get("day") is not int or raw.day<1 or raw.day>s.day:
		return {}
	if typeof(raw.get("start")) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(raw.start)):
		return {}
	if raw.start<raw.day*1440.0 or raw.start>now(s)+0.001 or raw.start>=(raw.day+1)*1440.0 or raw.get("taken") is not bool:
		return {}
	return raw

static func age(s: State) -> float:
	var t := ticket(s)
	return maxf(0.0,now(s)-t.start) if t else -1.0

static func waiting(s: State) -> bool:
	var t := ticket(s)
	return t and not t.taken

static func warm(s: State) -> bool:
	var t := age(s)
	return t>=arrival(s) and t<arrival(s)+1440.0

static func offered(s: State) -> bool:
	var t := ticket(s)
	return s.mode=="field" and s.region==0 and s.pos.distance_to(BENCH)<=2.4 and s.near("workbench") and (t.is_empty() or (t.day<s.day and t.taken))

static func bench(s: State) -> Dictionary:
	if offered(s):
		return s.row("kindling:%d"%s.day,"Send Rowan to the tavern","2 wood for a bowl of Harold’s stew","wood")
	if waiting(s):
		return s.row("close","Follow Rowan to the tavern" if age(s)<arrival(s) else "Stew at the Rusty Tankard","Collect your bowl at the counter","stew")
	return {}

static func send(s: State, stamp: String) -> String:
	if not offered(s) or stamp!="kindling:%d"%s.day:return ""
	if not s.trade({"wood":2},{}):
		s.notify("Chop a tree for two pieces of wood.")
		return "close"
	s.flags[KEY]={"day":s.day,"start":now(s),"taken":false}
	s.notify("Rowan’s taking the wood south. Meet him at the Rusty Tankard." if s.flags.get("southbank",false) else "Rowan’s taking the wood north. Meet him at the Rusty Tankard.")
	s.sound("pick")
	return "close"

static func collect(s: State, stamp: String) -> bool:
	var t := ticket(s)
	if not t or t.taken or stamp!=str(t.day) or age(s)<arrival(s):return false
	if s.mode!="room" or s.place!="tavern" or not (s.near("bar") or s.near("harold")):return false
	if not s.trade({},{"stew":1}):
		s.notify("Make room in your pack. Harold will keep your bowl warm.")
		return false
	t.taken=true
	s.notify("Harold slips you a bowl. “Your gran always saved me the heel of the loaf.”")
	s.sound("quest")
	return true
