extends SceneTree

const State = preload("res://core/state.gd")
const Craft = preload("res://craft/craft.gd")
const Gear = preload("res://craft/gear.gd")
const Home = preload("res://craft/home.gd")
const Smith = preload("res://craft/smithy.gd")

var checks := 0
var failures := 0

func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL " + message)

func find_row(rows: Array, id: String) -> Dictionary:
	for row: Dictionary in rows:
		if row.id == id:
			return row
	return {}

func _initialize() -> void:
	var s := State.new()
	var craft := Craft.new()
	s.trade_fn = craft.trade
	s.near_fn = func(_id: String) -> bool: return true
	craft.start(s)
	s.bag = {"sword":2, "hide_coat":1, "iron":10}
	s.craft.armor = "hide_coat"
	s.craft.chests = {"home":{}, Vector2i(0,0):{}}
	s.craft.erase("gear")
	Gear.migrate(s)
	var swords: Array = Gear.items(s, "bag", "sword")
	expect(swords.size() == 2, "two individual swords registered")
	if swords.size() != 2:
		quit(1)
		return
	var equipped := str(s.craft.gear.equipped_weapon)
	var spare: Dictionary = swords[0] if str(swords[1].id) == equipped else swords[1]
	spare.durability = 47
	spare.affix = "keen"
	s.pos = Vector2.ZERO
	s.blocks[Vector2i.ZERO] = ["chest", "anvil"]
	var put_panel: Dictionary = Home.chest_panel(s, Vector2i.ZERO, true)
	var put_cmd := "geartransfer:put:%s:0:0" % spare.id
	var put_row := find_row(put_panel.rows, put_cmd)
	expect(not put_row.is_empty(), "spare gear has a specific storage action")
	expect(put_row.get("label", "").contains("47/100") and put_row.get("label", "").contains("Keen"), "storage displays condition and affix")
	expect(find_row(put_panel.rows, "geartransfer:put:%s:0:0" % equipped).is_empty(), "equipped weapon is excluded")
	expect(find_row(put_panel.rows, "geartransfer:put:%s:0:0" % s.craft.gear.equipped_armor).is_empty(), "equipped armor is excluded")
	expect(find_row(put_panel.rows, "transfer:put:sword:1:0:0").is_empty(), "bulk gear transfer is absent")
	expect(not Home.transfer(s, Vector2i.ZERO, true, "sword", 1), "bulk gear transfer is rejected")
	craft.act(s, "geartransfer:put:%s:0:0" % equipped)
	expect(str(s.craft.gear.instances[equipped].location) == "bag", "equipped gear cannot be deposited through a forged action")
	craft.act(s, put_cmd)
	expect(spare.location is Vector2i and spare.location == Vector2i.ZERO and int(s.bag.get("sword",0)) == 1 and int(s.craft.chests[Vector2i.ZERO].get("sword",0)) == 1, "specific spare moved to field chest")
	var take_panel: Dictionary = Home.chest_panel(s, Vector2i.ZERO, false)
	var take_cmd := "geartransfer:take:%s:0:0" % spare.id
	expect(not find_row(take_panel.rows, take_cmd).is_empty(), "withdraw row identifies stored piece")
	craft.act(s, take_cmd)
	expect(spare.location is String and spare.location == "bag" and int(s.bag.get("sword",0)) == 2 and int(spare.durability) == 47 and spare.affix == "keen", "withdrawal preserves that piece and metadata")
	var menu: Array = Smith.menu(s, "anvil", ":0:0")
	var serial := int(s.craft.serial)
	var repair_cmd := "repair:%s:%d:0:0" % [spare.id, serial]
	var repair_row := find_row(menu, repair_cmd)
	expect(not repair_row.is_empty(), "damaged piece has specific repair action")
	expect(repair_row.get("detail", "").contains("3 Iron"), "repair displays correct material cost")
	expect(find_row(menu, "repair:%s:%d:0:0" % [equipped, serial]).is_empty(), "undamaged item has no repair action")
	s.pos = Vector2(100,100)
	craft.act(s, repair_cmd)
	expect(int(spare.durability) == 47 and s.bag.iron == 10, "repair requires a nearby anvil")
	s.pos = Vector2.ZERO
	craft.act(s, repair_cmd)
	expect(int(s.craft.gear.instances[spare.id].durability) == 100 and s.bag.iron == 7, "repair spends exact materials and restores selected item")
	craft.act(s, repair_cmd)
	expect(s.bag.iron == 7, "stale repair action cannot spend twice")
	print("GEAR UI: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))
