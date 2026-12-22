extends SceneTree
const State = preload("res://core/state.gd")
const Combat = preload("res://combat/combat.gd")
const Gear = preload("res://craft/gear.gd")
const Fighter = preload("res://arena/fighter.gd")
const Catalog = preload("res://combat/catalog.gd")
var checks := 0
var failures := 0
func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr(text)
func _initialize() -> void:
	var s := State.new()
	var game := Combat.new()
	game.start(s)
	Gear.migrate(s)
	var item: Dictionary = s.craft.gear.instances[s.craft.gear.equipped_weapon]
	s.stamina = 0.0
	game._begin(s, Vector2.RIGHT)
	check(item.durability == 100, "Rejected field attack wore equipment")
	s.stamina = 100.0
	game._begin(s, Vector2.RIGHT)
	check(item.durability == 99, "Accepted field attack did not wear once")
	Fighter.prepare(s.arena)
	s.stamina = 0.0
	Fighter._attack(s, false, false)
	check(item.durability == 99, "Rejected arena attack wore equipment")
	s.stamina = 100.0
	Fighter._attack(s, false, false)
	check(item.durability == 98, "Accepted arena attack did not wear once")
	item.affix = "sturdy"
	item.wear_phase = 0
	game._begin(s, Vector2.RIGHT)
	check(item.durability == 98 and item.wear_phase == 1, "Sturdy first attack")
	Fighter._attack(s, false, false)
	check(item.durability == 97 and item.wear_phase == 0, "Sturdy cross-mode attack")
	item.affix = "plain"
	var full := Catalog.damage(s)
	item.durability = 0
	check(is_equal_approx(Catalog.damage(s), full * 0.6), "Broken weapon power")
	item.durability = 100
	item.affix = "keen"
	check(is_equal_approx(Catalog.damage(s), full * 1.12), "Keen weapon power")
	print("Equipment combat integration checks=", checks, " failures=", failures)
	quit(1 if failures else 0)
