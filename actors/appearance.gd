extends RefCounted
## One set of cosmetic IDs shared by the dressing room and world actors.
## IDs are saved by index. Append new options without reordering the originals.
const State = preload("res://core/state.gd")
const Cloak = preload("res://actors/cloak.gd")

const OPTIONS := {
	"body": ["Traveler", "Lithe", "Broad"],
	"skin": ["Clay", "Umber", "Copper", "Sienna", "Honey", "Pearl"],
	"hair": ["Sweep", "Crop", "Curls", "Braid", "Crest"],
	"color": ["Chestnut", "Raven", "Auburn", "Ember", "Wheat", "Silver"],
	"beard": ["None", "Stubble", "Goatee", "Full"],
	"outfit": ["Pilgrim", "Ranger", "Warden", "Mystic"],
	"cloak": Cloak.DYES,
	"pin": Cloak.PINS,
	"hood": ["Ivory", "Off", "Midnight"],
	"accessory": ["None", "Hoops", "Warpaint", "Circlet"],
}

const SWATCHES := {
	"skin": [Color("#bc7750"), Color("#663c32"), Color("#915238"), Color("#d59667"), Color("#e9b087"), Color("#f2cfad")],
	"color": [Color("#392729"), Color("#191e2a"), Color("#925038"), Color("#bb5c31"), Color("#e5bc72"), Color("#cac7bd")],
	"cloak": Cloak.COLORS,
	"pin": [Color("#a28b71"), Color("#fed373"), Color("#82e3eb")],
}

# These are starting looks only. Equipment, stats and difficulty are independent.
const PRESETS := [
	{"body":0, "skin":0, "hair":0, "color":0, "beard":0, "outfit":0, "cloak":0, "pin":0, "hood":0, "accessory":0},
	{"body":1, "skin":1, "hair":3, "color":1, "beard":0, "outfit":1, "cloak":2, "pin":1, "hood":1, "accessory":1},
	{"body":2, "skin":4, "hair":1, "color":2, "beard":3, "outfit":2, "cloak":1, "pin":0, "hood":1, "accessory":2},
	{"body":0, "skin":2, "hair":2, "color":5, "beard":0, "outfit":3, "cloak":3, "pin":2, "hood":2, "accessory":3},
]

static func preset(index: int) -> Dictionary:
	return PRESETS[index if index >= 0 and index < PRESETS.size() else 0].duplicate()

static func _valid(key: String, value: Variant) -> bool:
	return value is int and value >= 0 and value < OPTIONS[key].size()

static func normalize(input: Dictionary) -> Dictionary:
	var result := {}
	for key: String in OPTIONS:
		var value: Variant = input.get(key)
		result[key] = value if _valid(key,value) else 0
	return result

static func from_state(s: State) -> Dictionary:
	if s == null:
		return preset(0)
	var saved: Variant = s.flags.get("appearance")
	var source: Dictionary = saved if saved is Dictionary else {}
	var result := normalize(source)
	# Read previews without migrating or writing the player's record. Salvage
	# cloak and pin separately if an older record has only the combined ID.
	var style := Cloak.safe(s.flags.get("pilgrim_style",0))
	if not _valid("cloak",source.get("cloak")):
		result.cloak = floori(style / float(Cloak.PINS.size()))
	if not _valid("pin",source.get("pin")):
		result.pin = style % Cloak.PINS.size()
	return result

static func apply(s: State, look: Dictionary) -> void:
	var clean := normalize(look)
	s.flags.appearance = clean
	s.flags.pilgrim_style = clean.cloak * Cloak.PINS.size() + clean.pin
