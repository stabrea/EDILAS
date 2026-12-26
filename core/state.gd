extends RefCounted

# Durable character and world. Only data above TRANSIENT is serialized.
var seed_value: int = 1927
var slot: int = 1
var day: int = 1
var minute: int = 480
var elapsed: float = 0.0
var clock: float = 0.0
var weather: String = "clear"
var mode: String = "field"
var place: String = ""
var pos: Vector2 = Vector2.ZERO
var facing: Vector2 = Vector2(1, 0)
var region: int = 0
var floor_no: int = 1
var chapter: int = 1
var unlocked: int = 0
var ending: String = ""
var cycle: int = 0
var difficulty: int = 1
var hp: float = 100.0
var stamina: float = 100.0
var max_hp: float = 100.0
var max_stamina: float = 100.0
var exposure: float = 0.0
var gold: int = 90
var level: int = 1
var xp: int = 0
var weapon: String = "sword"
var companion: String = ""
var bag: Dictionary = {}
var blocks: Dictionary = {}
var flags: Dictionary = {}
var story: Dictionary = {}
var craft: Dictionary = {}
var social: Dictionary = {}
var mark: Dictionary = {}
var battle: Dictionary = {}
var arena: Dictionary = {}
var travel: Dictionary = {}
var visited: Dictionary = {}
var depleted: Dictionary = {}
var claimed: Dictionary = {}
var modifiers: Dictionary = {}

# TRANSIENT callbacks bound by session coordinator.
var messages: Array[String] = []
var sounds: Array[String] = []
var trade_fn: Callable
var award_fn: Callable
var mod_fn: Callable
var block_fn: Callable
var tile_fn: Callable
var near_fn: Callable
var locate_fn: Callable

func row(id: String, label: String, detail: String = "", icon: String = "") -> Dictionary:
	return {"id": id, "label": label, "detail": detail, "icon": icon}

func count(id: String) -> int:
	return int(bag.get(id, 0))

func trade(cost: Dictionary, gain: Dictionary, gold_delta: int = 0) -> bool:
	return trade_fn.call(self, cost, gain, gold_delta) if trade_fn.is_valid() else false

func award(skill: String, amount: int) -> void:
	if award_fn.is_valid():
		award_fn.call(self, skill, amount)

func notify(text: String) -> void:
	messages.push_back(text)

func sound(id: String) -> void:
	sounds.push_back(id)

func mod(key: String) -> float:
	var value: float = float(modifiers.get(key, 0.0))
	if mod_fn.is_valid():
		value += float(mod_fn.call(self, key))
	return value

func blocked(p: Vector2i) -> bool:
	return block_fn.call(p) if block_fn.is_valid() else false

func tile(p: Vector2i) -> Dictionary:
	return tile_fn.call(p) if tile_fn.is_valid() else {}

func near(id: String) -> bool:
	return near_fn.call(id) if near_fn.is_valid() else false
