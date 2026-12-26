extends RefCounted
## The household pail is separate from the sealed skin for the ward.
## Save only settled stages. Motion is transient and never awards anything.
const State = preload("res://core/state.gd")
const Home = preload("res://journey/homelife.gd")
const LEDGER := "household_water_v1"
const EVENT := &"household_water_action"
const LIFT := 4.0
const SIP := 2.0
const HEALTH := 8.0
const ENERGY := 16.0
enum { EMPTY, CARRY, BASIN }
# The quest flask never draws from this supply.
const CAPACITY := 8
const BASIN_CELL := Vector2i(-1,-4)
const STAND := Vector2(BASIN_CELL)+Vector2(-.17,.12)
const STANCE := STAND+Vector2.DOWN*.785

# The area beside the hearth used to be walkable. Move a loaded visitor
# only if the new table overlaps their actual foot cells. Live input and
# the older, unfurnished room layout keep their existing coordinates.
static func clear_stand_on_restore(s:State)->void:
	if s.mode!="room" or s.place!="home" or not s.flags.get("southbank",false):return
	const Body=preload("res://combat/space.gd")
	var feet_min:=Vector2i((s.pos-Body.FOOT).round())
	var feet_max:=Vector2i((s.pos+Body.FOOT).round())
	if Rect2i(feet_min,feet_max-feet_min+Vector2i.ONE).has_point(BASIN_CELL) and s.blocked(BASIN_CELL) and Body.fits(s,STANCE):
		s.pos=STANCE

static func _record(s: State) -> Dictionary:
	var data: Variant = s.flags.get(LEDGER,{})
	if data is Dictionary and data.get("step") is int and data.step in [EMPTY,CARRY,BASIN] and data.get("day") is int and data.day>=0 and data.day<=s.day and data.get("rev") is int and data.rev>=0 and data.rev<2147483647:
		return data
	return {"step":EMPTY,"day":0,"rev":0}

static func stage(s: State) -> int:
	return _record(s).step

static func amount(s: State) -> int:
	var data := _record(s)
	if data.step==EMPTY: return 0
	# Legacy pours discarded the sip flag. Their full basin stays full.
	var fallback := CAPACITY-1 if data.get("sipped",false)==true else CAPACITY
	var level:Variant=data.get("ladles",fallback)
	if level is int and level in [CAPACITY-1,CAPACITY]:
		return level
	return fallback

static func near_well(s: State) -> bool:
	return s!=null and s.mode=="field" and s.region==0 and s.hp>0.0 and s.story.get("water",false) and s.near("well")

static func can_wash(s: State) -> bool:
	return Home.available(s) and s.story.get("water",false)

static func active(s: State,route: String) -> bool:
	return (route in ["water:well","story:water"] and near_well(s)) or (route=="water:wash" and can_wash(s))

func panel(s: State, page: String) -> Dictionary:
	var well := page=="well"
	if not active(s,"water:"+page):
		return {"title":"Household water","body":"Draw the ward’s water first, then visit the well or your hearth.","rows":[s.row("back","Return")]}
	var data := _record(s)
	var rows: Array[Dictionary] = []
	var line := ""
	var token := ":%d"%data.rev
	var measure := "%d of %d ladlefuls" % [amount(s), CAPACITY]
	match data.step:
		EMPTY:
			if well:
				line = "The well is clear. Bring a bucket home to wash."
				rows.append(s.row("pail:draw"+token,"Draw a bucket","4 stamina","waystone"))
			else:
				line = "The blue bowl is empty. Draw a bucket at Haven’s well."
		CARRY:
			if well:
				line = measure + ". Bring the pail to the farmhouse bed or hearth."
				if amount(s)==CAPACITY:
					rows.append(s.row("pail:sip"+token,"Drink a ladleful","Up to 2 stamina · enough left to wash","waystone"))
			else:
				line = "Grandmother always left a clean cloth beside the bowl."
				rows.append(s.row("pail:pour"+token,"Fill the blue bowl",measure,"waystone"))
		BASIN:
			if well:
				line = measure + " in the blue bowl at home."
			else:
				line = measure + ". The water is cold and clear."
				var effect := "+8 health and +16 stamina" if data.day<s.day else "Already refreshed today"
				rows.append(s.row("pail:wash"+token,"Wash up",effect,"heart"))
	rows.append(s.row("close","Put down the rope" if well else "Fold the cloth"))
	return {"title":"Haven’s well" if well else "The blue bowl","body":line,"rows":rows}

func act(s: State,action: String) -> String:
	if not s or not action.begins_with("pail:"): return ""
	var data := _record(s)
	var rev: int = data.rev
	var next: int = data.step
	var day: int = data.day
	var before := amount(s)
	var after := before
	var what := action.get_slice(":",1)
	if action!="pail:%s:%d"%[what,rev]: return ""
	match what:
		"draw":
			if not near_well(s) or next!=EMPTY: return ""
			if s.stamina<LIFT:
				s.notify("Catch your breath. Drawing water takes 4 stamina.")
				return ""
			s.stamina -= LIFT
			next = CARRY
			after = CAPACITY
		"sip":
			if not near_well(s) or next!=CARRY or before!=CAPACITY:return ""
			after-=1
			s.stamina=minf(s.max_stamina,s.stamina+SIP)
		"pour":
			if not can_wash(s) or next!=CARRY: return ""
			next = BASIN
		"wash":
			if not can_wash(s) or next!=BASIN: return ""
			next = EMPTY
			after = 0
			if day<s.day:
				var hp := minf(s.max_hp-s.hp,HEALTH)
				var stamina := minf(s.max_stamina-s.stamina,ENERGY)
				s.hp += hp
				s.stamina += stamina
				day = s.day
				if hp>0.0 or stamina>0.0:
					s.notify("Refreshed  ·  +%d health  ·  +%d stamina"%[roundi(hp),roundi(stamina)])
			else:
				s.notify("Clean again. Rest until dawn to refresh.")
		_: return ""
	s.flags[LEDGER] = {"step":next,"day":day,"rev":rev+1,"sipped":what=="sip","ladles":after}
	s.set_meta(EVENT,{"id":rev+1,"action":what,"mode":s.mode,"place":s.place,"before":before})
	s.sound("pour")
	return ""
