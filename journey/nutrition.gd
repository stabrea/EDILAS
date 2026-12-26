extends RefCounted
## Food is preparation for a journey. Empty stomachs never take health or prevent actions.
const State = preload("res://core/state.gd")
const Swimming = preload("res://journey/swimming.gd")
const Book = preload("res://craft/book.gd")
const Stock = preload("res://craft/stock.gd")
const FULL := 100.0
const HUNGRY := 25.0
const MEAL_TIME := 0.8
const ACTIVE_MODES := ["field","shadow_field","dungeon"]
const DRAIN_SCALE := [0.65,1.0,1.15]
const QUICK := ["apple","berry","trail_mix","camp_fish","skewer","stew"]
const FRUIT := {"berry":{"hp":4,"stamina":3,"name":"Berry"},"apple":{"hp":6,"stamina":4,"name":"Apple"}}
const FILL := {
	"berry":10,"apple":16,"trail_mix":25,"skewer":34,"camp_fish":32,"stew":55,
	"omelet":42,"fish_pie":65,"feast":90,"ale":8,"tonic":5,"ember_cordial":8,
	"root_glaze":36,"fern_roll":34,"fire_ribs":50,"tide_chowder":45,
	"dune_cake":40,"dusk_fillet":48,"sunrise_roast":74
}

static func level(s: State) -> float:
	var value: Variant = s.flags.get("fullness_v1",FULL)
	if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(value)):
		return FULL
	return clampf(float(value),0.0,FULL)

static func record_meal(s: State, item: String) -> void:
	s.flags.last_meal_at = s.elapsed
	s.flags.last_meal_item = item
	# This receipt is transient so the last bite won't replay on load.
	s.set_meta(&"serving_id",int(s.get_meta(&"serving_id",0))+1)

static func eat_phase(s: State) -> float:
	var last: Variant = s.flags.get("last_meal_at",-1.0)
	if typeof(last) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(last)) or float(last)<0.0:
		return -1.0
	var age := s.elapsed - float(last)
	return age/MEAL_TIME if age>=0.0 and age<MEAL_TIME else -1.0

static func tick(s: State, dt: float) -> void:
	if s.mode not in ACTIVE_MODES or dt<=0.0 or not is_finite(dt):
		return
	# One real second is one game minute. A whole day of steady walking costs
	# 48 points. Ordinary menus, rooms and duels have no passive drain.
	var exertion := 1.0
	if s.battle.get("moving",false):
		exertion += 1.0
	if s.battle.get("aggro",false):
		exertion += 0.5
	_drain(s, dt * exertion)

static func spend_time(s: State, minutes: int, working: bool) -> void:
	if minutes <= 0:
		return
	# A passenger rests. A paid shift costs the same as walking, regardless
	# of any movement or combat input left over when the menu opened.
	s.flags.erase("last_meal_at")
	_drain(s, float(minutes) * (2.0 if working else 1.0))

static func _drain(s: State, effort: float) -> void:
	var before := level(s)
	var after := maxf(0.0,before-effort*DRAIN_SCALE[s.difficulty]/60.0)
	s.flags.fullness_v1 = after
	if before>HUNGRY and after<=HUNGRY:
		s.notify("Hungry. Eat a snack or cook at the stove.")

static func rest(s: State, recovery: float = 1.0) -> void:
	# A full night still offers a way back from empty provisions. Never
	# take away an existing meal or replay its hand animation on waking.
	s.flags.erase("last_meal_at")
	var before := level(s)
	s.flags.fullness_v1 = lerpf(before, maxf(before,40.0), recovery)

static func stamina_bonus(s: State) -> float:
	if s.mode not in ACTIVE_MODES or s.difficulty == 0:
		return 0.0
	# Even at zero fullness, retain at least 19 of the base 22 stamina/sec.
	return -3.0*clampf((HUNGRY-level(s))/HUNGRY,0.0,1.0)

static func nourishment(item: String) -> int:
	var base := Stock.base(item)
	return mini(100,roundi(float(FILL.get(base,0))*(1.0+Stock.grade(item)*0.1)))

static func meal_info(item: String) -> Dictionary:
	var dish: Array = Book.MEALS[Stock.base(item)]
	var factor: float = Stock.POWER[Stock.grade(item)]
	var effects: Dictionary = dish[5].duplicate()
	for key: String in effects:
		var boost := float(effects[key])*factor
		effects[key] = minf(boost,0.8) if key=="resistance" else roundf(boost)
	return {"name":dish[0],"role":dish[1],"hp":roundi(dish[2]*factor),"stamina":roundi(dish[3]*factor),
		"left":float(dish[4]),"effects":effects,"item":item}

static func quick_item(s: State) -> String:
	if s.mode == "arena" or s.hp<=0.0 or eat_phase(s)>=0.0 or Swimming.active(s):
		return ""
	if level(s)>95.0 and s.hp>=s.max_hp:
		return ""
	return future_item(s)

static func future_item(s: State) -> String:
	var buffs: Dictionary = s.craft.get("buffs",{})
	for item: String in QUICK:
		if s.count(item)<=0:
			continue
		if FRUIT.has(item) or not buffs.has(Book.MEALS[item][1]):
			return item
	return ""

static func eat_best(s: State) -> bool:
	if s.mode=="arena" or s.hp<=0.0 or eat_phase(s)>=0.0:
		return false
	if Swimming.active(s):
		s.notify("Reach the shore before eating.")
		return false
	var item := quick_item(s)
	if item.is_empty():
		s.notify("Already full." if s.hp>=s.max_hp and level(s)>95.0 else "No quick snack. Check Food in your pack.")
		return false
	return eat(s,item,false)

static func eat(s: State, item: String, confirmed: bool) -> bool:
	var base := Stock.base(item)
	if s.mode=="arena" or s.hp<=0.0 or s.count(item)<=0:
		return false
	if Swimming.active(s):
		s.notify("Reach the shore before eating.")
		return false
	var fruit := FRUIT.has(item)
	if fruit and s.hp>=s.max_hp and level(s)>95.0:
		s.notify("Already full.")
		return false
	if not fruit and not Book.MEALS.has(base):
		return false
	var dish: Dictionary = FRUIT[item] if fruit else meal_info(item)
	if not fruit and not confirmed and s.craft.buffs.has(dish.role):
		return false
	if not s.trade({item:1},{}):
		return false
	var before_hp := s.hp
	var before := level(s)
	s.hp = minf(s.max_hp,s.hp+float(dish.hp))
	s.stamina = minf(s.max_stamina,s.stamina+float(dish.stamina))
	if not fruit:
		s.craft.buffs[dish.role] = dish
	s.flags.fullness_v1 = minf(FULL,before+nourishment(item))
	record_meal(s,base)
	s.sound("eat")
	var gains := PackedStringArray()
	if s.hp>before_hp:
		gains.append("+%d HP" % ceili(s.hp-before_hp))
	if level(s)>before:
		gains.append("+%d food" % ceili(level(s)-before))
	if not fruit:
		gains.append("%s %ds" % [dish.role,dish.left])
	s.notify(str(dish.name)+"  ·  "+", ".join(gains))
	return true
