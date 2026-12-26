extends RefCounted
## Optional slower mornings start by sleeping at the farmhouse.
## Keep time and inventory on the same record as the ordinary journey.
const Stance=preload("res://journey/stance.gd")
const State=preload("res://core/state.gd")
const Works=preload("res://craft/workshop.gd")
const Stock=preload("res://craft/stock.gd")
const Nutrition=preload("res://journey/nutrition.gd")
const BED:=Vector2(-4,-3)
const RANGE_TOP:=Vector2(4,-2.10)
const TABLE:=Vector2(2,0)
const RISE:=6.8
const BUTTON:=5.8
const SIMMER:=12.0

const WAKE_MINUTE := 7 * 60
const FULL_REST := 6.0 * 60.0

# The menu quote and both ways to sleep use the same wake-up time. At
# 07:00 the next bell is tomorrow, even if the clock has a partial minute.
static func minutes_to_bell(s:State)->int:
	var minutes := WAKE_MINUTE - s.minute
	return minutes if minutes > 0 else minutes + 1440

static func sleep_duration(s:State)->float:
	var fraction := s.clock if s.clock >= 0.0 and s.clock < 1.0 else 0.0
	return float(minutes_to_bell(s)) - fraction

static func rest_summary(s:State)->String:
	var duration := sleep_duration(s)
	var minutes := floori(duration)
	var length := "under 1 min" if minutes == 0 else "%d min" % minutes
	if minutes >= 60:
		length = "%dh %02dm" % [floori(duration/60.0),minutes%60]
	var benefit := "Full recovery." if duration >= FULL_REST else "Partial recovery. Full after 6h."
	return "Until 07:00  ·  %s. %s Saves on waking." % [length,benefit]

static func active(s:State)->bool:
	return s!=null and s.day>=1 and s.flags.get("haven_day",0)==s.day

static func at_home(s:State)->bool:
	return active(s) and s.mode=="room" and s.place=="home"

static func elapsed(s:State,key:String)->float:
	var t:Variant=s.flags.get(key,-100.)
	if not t is float and not t is int:return 100.
	var age:=s.elapsed-float(t)
	return age if is_finite(age) and age>=0. else 100.

static func locked(s:State)->bool:
	if not at_home(s):return false
	return elapsed(s,"rise_at")<RISE or elapsed(s,"dress_at")<BUTTON or elapsed(s,"stir_start")<SIMMER

static func idle_hands(s:State)->void:
	Stance.reset(s)
	for key in ["dodge_buffer","attack_buffer","windup","swing","roll"]:
		s.battle[key]=0.
	s.battle.guard=false
	s.battle.moving=false

static func wake(s:State)->void:
	idle_hands(s)
	s.pos=BED
	s.facing=Vector2(-.68,-.73).normalized()
	s.flags.haven_day=s.day
	s.flags.rise_at=s.elapsed
	s.flags.put_on=false
	s.flags.erase("dress_at")
	s.flags.erase("stir_start")
	s.flags.erase("morning_bowl")
	s.flags.erase("morning_meal")
	s.clock=0.
	s.notify("The floor creaks. Grandmother left your things by the lamp.")

static func linen(s:State)->bool:
	return at_home(s) and (not s.flags.get("put_on",true) or elapsed(s,"dress_at")<2.84)

static func _stew(s:State)->String:
	var recent:Variant=s.flags.get("morning_bowl","")
	if s.flags.has("morning_bowl"):
		if recent is String and not recent.is_empty() and Stock.base(recent)=="stew" and s.count(recent)>0:
			return recent
		return ""
	for item:String in s.bag:
		if Stock.base(item)=="stew" and s.count(item)>0:return item
	return ""

static func task(s:State)->Dictionary:
	if not at_home(s) or locked(s) or s.hp<=0 or Nutrition.eat_phase(s)>=0.:return {}
	if s.battle.get("roll",0)>0 or s.battle.get("swing",0)>0 or s.battle.get("windup",0)>0 or Stance.current(s)=="jump":return {}
	if not s.flags.get("put_on",true):
		if s.pos.distance_to(BED)<1.5:
			return {"id":"put_on","name":"Dress for the road","kind":"day","p":Vector2i(-3,-4),"art":"bed"}
	elif not s.flags.has("stir_start") and s.pos.distance_to(RANGE_TOP)<.72 and s.count("carrot")>0 and s.count("herb")>0:
		return {"id":"soup","name":"Make root stew","kind":"day","p":Vector2i(4,-3),"art":"stove"}
	elif not s.flags.get("morning_meal",false) and s.pos.distance_to(TABLE)<1.88 and _stew(s)!="" and Nutrition.eat_phase(s)<0.:
		return {"id":"bowl","name":"Eat breakfast","kind":"day","p":Vector2i(2,0),"art":"table"}
	return {}

static func use(s:State,a:Dictionary)->bool:
	var action:=task(s)
	if action.is_empty() or action!=a:return false
	match a.id:
		"put_on":
			s.flags.dress_at=s.elapsed
			s.flags.put_on=true
			s.facing=Vector2(.96,.28).normalized()
			s.sound("pick")
		"soup":
			# Use the regular serial, inventory, mastery, and recipe guard.
			var before:=s.bag.duplicate()
			if not Works.make(s,"stew",1,false,s.craft.serial):return false
			for item:String in s.bag:
				if Stock.base(item)=="stew" and s.count(item)>int(before.get(item,0)):
					s.flags.morning_bowl=item
					break
			s.flags.stir_start=s.elapsed
			s.facing=Vector2.UP
		"bowl":
			var dish:=_stew(s)
			if not Nutrition.eat(s,dish,true):return false
			s.flags.morning_meal=true
			s.facing=s.pos.direction_to(TABLE)
		_:return false
	idle_hands(s)
	return true

static func hint(s:State)->String:
	if not at_home(s):return ""
	if elapsed(s,"rise_at")<RISE:return "Morning at Grandmother’s"
	if elapsed(s,"dress_at")<BUTTON:return "Fastening the cloak"
	if not s.flags.get("put_on",true):return "Dress beside the bed"
	if elapsed(s,"stir_start")<SIMMER:return "Root stew over the fire"
	if s.flags.get("morning_meal",false):return ""
	if _stew(s)!="":return "Take a bowl to the table"
	if not s.flags.has("stir_start") and s.count("carrot") and s.count("herb"):return "Cook by the stove"
	return ""
