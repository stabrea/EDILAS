extends RefCounted
## A single exposure meter gives distinct biomes leverage over route choices.
## The field guide and HUD use the same sample as the simulation.

const World = preload("res://world/world.gd")
const State = preload("res://core/state.gd")
const Nodes = preload("res://journey/nodes.gd")
const STEP := 0.125
const DEGRADE := [0.0, 0.15, 0.25, 0.3, 0.4, 0.6, 0.0]
const BASE_RATE := [0.0, 1.25, 1.9, 1.1, 1.8, 1.7, 0.0]
const WARD_RADIUS := 5
const MAX_WARDS := 24
const ADJACENT := [Vector2i(1,0),Vector2i(1,1),Vector2i(0,1),Vector2i(-1,1),
	Vector2i(-1,0),Vector2i(-1,-1),Vector2i(0,-1),Vector2i(1,-1)]
const ADVICE := {
	"Spores":"Seek fire or a ward. Gathering Rotwood herbs lowers exposure.",
	"Heat":"Cool down under a roof. Nights are kinder here.",
	"Cold":"Find a campfire or put on a hide coat.",
	"Air":"Catch your breath by the shrine, stairs or entrance.",
	"Echo":"Wait for the quiet. The clock turns every 30 minutes.",
	"Fracture":"Find a lamp, your companion or a warm room.",
	"Shadow":"Stand beside a violet fissure to draw its strength.",
	"Frost":"Warm yourself at the shrine. A hide coat helps.",
	"Rift":"Return to the entrance or shrine for a breather."
}
const WEATHER_POOL := [
	["clear","clear","rain","rain","fog","storm"],
	["clear","clear","clear","rain","clear","storm"],
	["clear","fog","rain","clear","fog","storm"],
	["clear","snow","snow","snow","fog","clear"]
]
var _towns: Array[Vector2i] = []

func bind(world: World) -> void:
	_towns.clear()
	for a: Dictionary in world.atlas.anchors:
		if a.kind == "town":
			_towns.append(a.p)

static func forecast(seed_value: int, day: int) -> String:
	if day == 1:
		return "clear"
	var season := floori((day - 1) / 7.0) % 4
	var value := ("sky/%d/%d" % [seed_value,day]).hash()
	return WEATHER_POOL[season][value % WEATHER_POOL[season].size()]

static func _near_rift(s: State, p: Vector2i) -> bool:
	for dir: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT]:
		if s.tile(p + dir).get("ground") == "hazard":
			return true
	return false

static func ward_at(s: State, p: Vector2i) -> bool:
	for point: Vector2i in s.flags.eco.wards:
		if point.distance_squared_to(p) <= WARD_RADIUS * WARD_RADIUS and int(s.flags.eco.wards[point]) > s.day:
			return true
	return false

static func ward_error(s: State) -> String:
	if s.unlocked < 1:
		return "The first gate keeps the sprout."
	if s.mode != "field" or s.region not in [1,2,3,4,5]:
		return "A sprout needs open ground in a tainted region."
	if s.tile(Vector2i(s.pos.round())).get("ground","") in ["water","hazard"]:
		return "Step onto dry ground to plant a sprout."
	if ward_at(s,Vector2i(s.pos.round())):
		return "There is already a ward here."
	if s.flags.eco.wards.size() >= MAX_WARDS:
		return "All 24 sprouts are in bloom. The oldest will fade in three days."
	if s.count("herb") < 2 or s.count("crystal") < 1:
		return "Bring 2 herbs and 1 crystal."
	return ""

static func plant(s: State) -> bool:
	var reason := ward_error(s)
	if not reason.is_empty():
		s.notify(reason)
		return false
	if not s.trade({"herb":2,"crystal":1}, {}):
		s.notify("The sprout needs 2 herbs and 1 crystal.")
		return false
	s.flags.eco.wards[Vector2i(s.pos.round())] = s.day + 3
	s.notify("A ring of clear air. It will hold through day %d." % (s.day + 2))
	s.sound("plant")
	return true

func _shelter(s: State, p: Vector2i, tile: Dictionary) -> String:
	if s.mode == "room":
		return "Hearth"
	if s.mode == "shadow_field":
		if tile.get("protected",false) or s.near("shadow_exit"):
			return "Return gate"
		if _near_rift(s,p):
			return "Healing fissure"
		return ""
	if s.mode == "dungeon":
		if s.place == "shadow" and _near_rift(s,p):
			return "Healing fissure"
		if tile.get("protected",false) or s.near("shrine") or s.near("stairs"):
			return "Clear air"
		return ""
	if s.mode != "field":
		return "Rest"
	if s.region in [0,6]:
		return "Clear air"
	if s.flags.get("law","") == "heal" and s.region == 1:
		return "New growth"
	if tile.get("ground") == "road" and s.flags.get("law","") == "haven":
		return "Sanctuary road"
	if ward_at(s,p):
		return "Living ward"
	for city: Vector2i in _towns:
		if p.distance_squared_to(city) <= 36:
			return "Town lights"
	if "roof" in s.blocks.get(p,[]):
		return "Shelter"
	if s.near("campfire"):
		return "Campfire"
	if s.near("lantern"):
		return "Lantern"
	for dir: Vector2i in ADJACENT:
		if s.tile(p + dir).get("object","") == "lamp":
			return "Road lamp"
	return ""

static func _blight(s: State, p: Vector2i) -> float:
	if s.region in [0,6] and s.place not in ["rift","shadow"]:
		return 0.0
	# Bands advance one tile each day independently of which chunks were loaded.
	# No changes to terrain or passability. The 28-day tide briefly raises them.
	var phase := posmod(absi(p.x) + absi(p.y) + s.seed_value % 28 - s.day,28)
	var level := float(DEGRADE[s.region]) + (0.18 if phase <= 4 else 0.0)
	if Nodes.surge(s.day):
		level += 0.2
	if s.region == 1 and s.story.get("clears",{}).has(1):
		level *= 0.35
	if s.flags.get("law","") == "heal" and s.region == 1:
		level = 0.0
	if s.ending == "sacrifice":
		level *= 0.3
	return clampf(level,0.0,1.0)

func sample(s: State) -> Dictionary:
	var p := Vector2i(s.pos.round())
	var tile := s.tile(p)
	var shelter := _shelter(s,p,tile)
	var result := {"shelter":shelter, "label":"", "rate":-10.0, "blight":0.0}
	if not shelter.is_empty():
		return result
	var blight := _blight(s,p)
	var night := s.minute < 360 or s.minute >= 1080
	var rate := float(BASE_RATE[s.region])
	var label: String = ["", "Spores", "Heat", "Cold", "Echo", "Fracture", ""][s.region]
	# Carried keepsakes slow exposure and persist through a defeat.
	if s.region in [2,3,4,5] and s.unlocked >= s.region:
		rate *= 0.8
	if s.place in ["shadow", "shadow_world"]:
		label = "Shadow"
		rate = 1.5
	elif s.place == "rift":
		label = "Rift"
		rate = 1.35
	elif s.place == "dungeon9":
		label = "Frost"
		rate = 1.75
	elif s.region == 3 and s.mode == "dungeon":
		label = "Air"
		rate = 1.85 if s.unlocked >= 3 else 2.4
	elif s.region == 4 and s.minute % 30 < 10:
		rate = -2.0
	elif s.region == 2 and night:
		rate *= 0.6
	elif s.region == 1 and s.story.get("clears",{}).has(1):
		rate *= 0.45
	if s.flags.get("law","") == "heal" and s.region == 1:
		rate = -10.0
	if label in ["Frost","Cold"]:
		if s.craft.get("armor","") == "hide_coat":
			rate *= 0.4
		if s.craft.get("buffs",{}).has("Heart"):
			rate *= 0.65
	if rate > 0.0:
		if s.mode == "field":
			if tile.get("ground") == "road":
				rate *= 0.45
			if s.weather == "storm" or (s.region == 1 and s.weather == "rain") or (s.region == 3 and s.weather == "snow"):
				rate *= 1.25
		if not s.companion.is_empty():
			rate *= 0.85
		if s.ending == "sacrifice":
			rate *= 0.5
		if s.flags.eco.nerve < 25.0:
			rate *= 1.2
		var tuning: float = [0.4,1.0,1.35][s.difficulty]
		rate *= tuning * (1.0 + blight * 0.5) * (1.0 - clampf(s.mod("resistance"),-0.5,0.8))
	# Treat clear upper regions and harmless indoor floors as recovery.
	result.label = label
	result.rate = clampf(rate,-10.0,5.0) if not label.is_empty() else -10.0
	result.blight = blight
	return result

func _pulse(s: State) -> void:
	var env := sample(s)
	var eco: Dictionary = s.flags.eco
	eco.label = env.label
	eco.shelter = env.shelter
	s.flags.corruption = env.blight
	if env.shelter == "Healing fissure":
		s.hp = minf(s.max_hp,s.hp + 2.0 * STEP)
	var old := s.exposure
	s.exposure = clampf(s.exposure + float(env.rate) * STEP, 0.0,100.0)
	var calm: float = eco.nerve
	if env.rate <= 0.0:
		eco.nerve = minf(100.0,calm + STEP * 4.0)
	elif env.label in ["Echo","Shadow","Fracture","Rift"] or s.minute < 360 or s.minute >= 1080:
		eco.nerve = maxf(0.0,calm - STEP * (0.35 if s.companion else 1.0))
	if calm >= 25.0 and eco.nerve < 25.0 and not eco.shaken:
		s.notify("Nerves fraying. Exposure rises 20% faster. Find shelter.")
		eco.shaken = true
	if eco.nerve >= 60.0:
		eco.shaken = false
	if env.rate > 0.0 and not eco.learned.has(env.label):
		eco.learned[env.label] = true
		s.notify("%s  ·  %s" % ["Air supply" if env.label == "Air" else env.label, ADVICE[env.label]])
	if old < 70.0 and s.exposure >= 70.0 and not eco.warned:
		s.notify("30% air left. Look for the shrine." if env.label == "Air" else "Exposure 70%. Seek shelter soon.")
		s.sound("warning")
		eco.warned = true
	if s.exposure < 55.0:
		eco.warned = false
	if s.exposure < 90.0:
		eco.critical = false
	if s.exposure >= 100.0 and env.rate > 0.0:
		if not eco.get("critical",false):
			eco.critical = true
			s.notify("At your limit. Recover in shelter." if s.difficulty == 0 else "Exposed. Losing health until you find cover.")
			s.sound("warning")
		eco.danger += STEP
		if eco.danger >= 1.0:
			eco.danger -= 1.0
			if s.difficulty != 0:
				s.hp = maxf(0.0, s.hp - (4.0 if s.difficulty == 2 else 2.0))
				s.sound("hurt")
	else:
		eco.danger = 0.0

func tick(s: State, dt: float) -> void:
	if s.mode == "arena" or s.hp <= 0.0 or not is_finite(dt) or dt <= 0.0:
		return
	var eco: Dictionary = s.flags.eco
	eco.residual += dt
	while eco.residual >= STEP - 0.000000001 and s.hp > 0.0:
		eco.residual = maxf(0.0, eco.residual - STEP)
		_pulse(s)
