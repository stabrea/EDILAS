extends RefCounted
## Weather, gathering and noncombat danger share the session clock. No
## background timers, camera-driven spawns or offline penalties.

const World = preload("res://world/world.gd")
const State = preload("res://core/state.gd")
const Pressure = preload("res://journey/pressure.gd")
const Nodes = preload("res://journey/nodes.gd")
const Fishing = preload("res://journey/fishing.gd")
const RiverArt = preload("res://journey/river_art.gd")
const Timber = preload("res://journey/timber.gd")
const NOTES := [
	["Haven", "The wards hold. Within the town and on its roads, take a moment to breathe. Silas marks three fishing spots at the millpond."],
	["Rotwood", "Rain stirs the spores. Harvest a mushroom or herb here to clear 15 exposure. Purify the Grove to quiet the forest."],
	["Ashlands", "The heat charm takes 20% off the heat. Travelling after dusk cuts the remaining heat by 40%. Mine the black rock for extra ore."],
	["Drowned Depths", "Hide coats and a Heart meal keep the chill out. Below ground, the breathing charm slows air loss. Breathe at shrines, stairs and entry rooms."],
	["Bone Wastes", "Twice each hour time falls quiet. During minutes 00–09 and 30–39, exposure falls and crystal harvests double. Sand boots reduce the strain between echoes."],
	["The Void", "The anchor slows fractures. Take a companion to stay calm. In the Shadow World, stand beside a fissure to heal 2 HP per second."],
	["EDILAS", "The fruit hangs perfectly still. Wood bleeds essence here. A long cast may find gold resting on the bed of a stream."]
]
var _pressure := Pressure.new()
var _river := RiverArt.new()
var timber := Timber.new()

func bind(world: World) -> void:
	_pressure.bind(world)

func start(s: State) -> void:
	s.flags.eco = {"serial":0, "cast":{}, "log":{}, "wards":{}, "learned":{}}
	s.weather = Pressure.forecast(s.seed_value,s.day)
	rest(s)

func rest(s: State) -> void:
	s.exposure = 0.0
	s.flags.corruption = 0.0
	s.flags.eco.merge({
		"residual":0.0, "danger":0.0, "nerve":100.0, "warned":false,
		"shaken":false, "critical":false, "label":"", "shelter":""
	},true)

func day(s: State) -> void:
	s.weather = Pressure.forecast(s.seed_value,s.day)
	s.flags.eco.cast = {}
	Nodes.dawn(s)
	var wards: Dictionary = s.flags.eco.wards
	for p: Vector2i in wards.keys():
		if int(wards[p]) <= s.day:
			wards.erase(p)
	if Nodes.surge(s.day) and s.unlocked > 0:
		s.notify("High tide. Stronger Corruption and extra crystal from wild nodes.")
	elif s.weather == "storm":
		s.notify("Thunder on the ridge. Stay on the roads for lower exposure.")

func tick(s: State, dt: float) -> void:
	_pressure.tick(s,dt)

func depleted(s: State, p: Vector2i) -> bool:
	return Nodes.depleted(s,p)

func gather(s: State, p: Vector2i, id: String) -> String:
	var reason := Nodes.error(s,p,id)
	if not reason.is_empty():
		s.notify(reason)
		return ""
	if id == "fish":
		return Fishing.open(s,p)
	var loot := Nodes.harvest(s,p,id)
	if Nodes.collect(s,p,id,loot,8):
		if id=="tree":
			preload("res://community/coppice.gd").cut(s,p)
		elif s.region == 1 and id in ["herb","mushroom"]:
			s.exposure = maxf(0.0,s.exposure - 15.0)
	return ""

func status(s: State) -> String:
	var eco: Dictionary = s.flags.eco
	if eco.shelter == "Healing fissure":
		return "Fissure  ·  +2 HP/s"
	if s.exposure > 0.0 and eco.shelter != "":
		return "Recovering  ·  %d%%" % ceili(s.exposure)
	if eco.label == "Air":
		return "Air  %d%%  ·  Find shrine" % ceili(100.0 - s.exposure)
	if eco.label == "Echo" and s.minute % 30 < 10:
		return "Quiet  ·  Double crystal"
	if eco.label != "" and s.exposure > 0.0:
		var hint := "  ·  Seek cover" if s.exposure >= 70.0 else ""
		if hint == "" and eco.nerve < 25.0:
			hint = "  ·  Shaken"
		return "%s  %d%%%s" % [eco.label,ceili(s.exposure),hint]
	return ""

func _guide(s: State) -> Dictionary:
	var env := _pressure.sample(s)
	var next := Pressure.forecast(s.seed_value,s.day+1)
	var body := "Day %d   ·   %s today   ·   %s tomorrow\n" % [s.day,s.weather.capitalize(),next.capitalize()]
	body += "Exposure %d%%   ·   Composure %d%%   ·   Local Corruption %d%%\n" % [ceili(s.exposure),roundi(s.flags.eco.nerve),roundi(float(env.blight)*100)]
	if env.rate > 0.0:
		body += "%s   +%.1f%% per second. %s" % [env.label,env.rate,Pressure.ADVICE[env.label]]
	else:
		body += "Exposure falls here. Rest at home to restore composure."
	if Nodes.surge(s.day) and s.unlocked > 0:
		body += "\nHigh tide gives extra crystal from gathering in tainted regions."
	var rows := [
		s.row("page:regions","On the road",NOTES[s.region][1],"map"),
		s.row("page:provisions","Packing for the wild","Clothing, shelter, food and the cost of exposure.","waystone"),
		s.row("page:creel","Silas’s river notes","Fish seen, landed and lost.","fish"),
		s.row("page:gather","Gathering","Yield, tools and regrowth.","prospector_pick")
	]
	if s.unlocked >= 1:
		var detail := Pressure.ward_error(s)
		if detail.is_empty():
			detail = "Plant here for 2 herbs and 1 crystal. Clears 5 tiles around you until day %d." % (s.day+3)
		rows.insert(0,s.row("page:ward","Purification sprout",detail,"herb"))
	return {"title":"Field guide","body":body,"rows":rows}

func _ward(s: State) -> Dictionary:
	var rows: Array[Dictionary] = []
	var body := "Clear the air for five tiles around you. Fades at the start of day %d. The sprout leaves buildings and paths intact." % (s.day+3)
	var reason := Pressure.ward_error(s)
	if reason == "":
		rows.append(s.row("plant","Plant here","Spend 2 herbs and 1 crystal.","herb"))
	else:
		body += "\n" + reason
	for p: Vector2i in s.flags.eco.wards:
		body += "\nWard at (%d, %d)   ·   Fades on day %d" % [p.x,p.y,s.flags.eco.wards[p]]
	rows.append(s.row("back","Back to field guide"))
	return {"title":"Purification sprout","body":body,"rows":rows}

func _notes(s: State) -> Dictionary:
	var body := ""
	for i: int in range(s.unlocked+1):
		if i > 0:
			body += "\n\n"
		body += NOTES[i][0] + "\n" + NOTES[i][1]
	return {"title":"On the road","body":body, "rows":[s.row("back","Back to field guide")]}

func panel(s: State, page: String) -> Dictionary:
	match page:
		"guide": return _guide(s)
		"fish":
			var view := Fishing.panel(s)
			var cast: Dictionary = s.flags.eco.cast
			var species: String = cast.get("species","")
			view["sigil"] = _river.sigil(species, cast.get("line",0) if not species.is_empty() else 0)
			return view
		"creel": return Fishing.log_panel(s)
		"regions": return _notes(s)
		"ward": return _ward(s)
		"provisions":
			var body := "A road cuts exposure by 55%%. Stand beside a roadside lamp to recover. A town, roof, lantern, lit camp or sprout lets you recover. In dungeons, rest near a shrine, the entrance or the stairs.\n\nTonic, a waystone and a veil cloak resist exposure. Current resistance is %d%%.\n\nDarkness and fractured time fray your nerves. Below 25 composure, exposure rises 20%% faster. Companions slow both effects. Take shelter or sleep to steady yourself." % roundi(clampf(s.mod("resistance"),-0.5,0.8)*100.0)
			body += "\n\nAt 100% exposure, " + ["Story mode prevents health loss.", "you lose 2 HP each second.", "you lose 4 HP each second."][s.difficulty]
			return {"title":"Packing for the wild","body":body, "rows":[s.row("go:craft:bag","Open pack","","bag"),s.row("go:craft:recipes","Browse recipes","","craft"),s.row("back","Back to field guide")]}
		"gather":
			return {"title":"Gathering","body":"Stand beside a trunk and choose Chop tree once. Your field hatchet takes two swings. An equipped axe takes one. Move to stop. Carrying a prospector’s pick adds one ore per outcrop. It does not affect fishing or plants.\n\nTrees take 8 stamina and grow back in 3 days. Outcrops take 10 and return in 2 days. Berry bushes take 4 and return in 2 days. Herbs and mushrooms take 3, a catch takes 6. All three return the next day.\n\nA full pack leaves the whole harvest in place.", "rows":[s.row("back","Back to field guide")]}
	if page.begins_with("fishnote:"):
		var id := page.get_slice(":",1)
		if Fishing.FISH.has(id):
			var note: Array = Fishing.FISH[id]
			var catch_text: String = {"trout":"One fish", "pike":"Two fish", "lantern":"One fish and one essence", "glass":"One fish and two crystal", "sun":"One fish, one essence and two crystal"}[id]
			return {"title":note[0],"sigil":_river.sigil(id),"body":str(note[1])+"\n\n"+catch_text+" per catch before tool bonuses. Grill at a campfire, or bake a pie for the tavern.", "rows":[s.row("back","Back to the catch log")]}
	return _guide(s)

func act(s: State, action: String) -> String:
	if action.begins_with("line:"):
		return Fishing.act(s,action)
	if action == "plant":
		return "close" if Pressure.plant(s) else ""
	return ""
