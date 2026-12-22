extends SceneTree

const State = preload("res://core/state.gd")
const Gear = preload("res://craft/gear.gd")
const Stock = preload("res://craft/stock.gd")

var failures := 0
var checks := 0

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)

func _initialize() -> void:
	var s := State.new()
	s.bag = {"sword":2, "iron":10}
	s.trade_fn = Stock.trade
	s.craft = {"armor":"", "chests":{"home":{"sword":1}, Vector2i(1,2):{"sword":1}}}
	Gear.migrate(s)
	check(Gear.valid_snapshot(s.craft,s.bag,s.weapon), "legacy migration conserves items")
	var carried := Gear.items(s,"bag","sword")
	check(carried.size() == 2 and carried[0].id != carried[1].id, "two swords have unique IDs")
	var equipped: String = s.craft.gear.equipped_weapon
	check(not Gear.transfer(s,"home",true,equipped), "equipped cannot be moved")
	var spare: String = carried[1].id if carried[0].id == equipped else carried[0].id
	check(Gear.transfer(s,"home",true,spare), "move spare into chest")
	check(Gear.valid_snapshot(s.craft,s.bag,s.weapon), "transfer conserves items")
	check(Gear.transfer(s,"home",false,spare), "move same item back")
	check(Gear.equip(s,spare), "equip specific duplicate")
	Gear.wear_weapon(s)
	check(Gear.items(s,"bag","sword")[1].durability < 100, "wear selected item")
	check(Gear.repair(s,spare), "repair worn item")
	check(Gear.valid_snapshot(s.craft,s.bag,s.weapon), "repair conserves items")
	check(Stock.trade(s, {}, {"sword":1}), "new gear enters via trade")
	check(Gear.items(s,"bag","sword").size() == 3 and Gear.valid_snapshot(s.craft,s.bag,s.weapon), "new item receives a distinct registered identity")
	var before: Dictionary = s.craft.gear.duplicate(true)
	var bag_before: Dictionary = s.bag.duplicate(true)
	check(not Stock.trade(s, {"iron":999}, {"bow":1}), "unaffordable trade rejected")
	check(s.craft.gear == before and s.bag == bag_before, "failed trade has no side effects")
	var protected := State.new()
	protected.trade_fn = Stock.trade
	protected.bag = {"sword":1}
	protected.craft = {"armor":"", "chests":{"home":{}}}
	Gear.migrate(protected)
	var frozen: Dictionary = protected.craft.gear.duplicate(true)
	check(not Stock.trade(protected, {"sword":1}, {}), "equipped weapon cannot be consumed")
	check(protected.craft.gear == frozen and protected.bag == {"sword":1}, "rejected debit leaves state unchanged")
	var full := State.new()
	full.bag = {"sword":36}
	full.craft = {"armor":"", "chests":{"home":{}}}
	Gear.migrate(full)
	var full_before: Dictionary = full.craft.gear.duplicate(true)
	check(not Stock.trade(full, {}, {"sword":1}), "full pack rejects additional gear")
	check(full.craft.gear == full_before and full.bag.sword == 36, "full pack leaves state unchanged")
	var broken: Dictionary = s.craft.duplicate(true)
	broken.gear.instances[spare].durability = 101
	check(not Gear.valid_snapshot(broken,s.bag,s.weapon), "out-of-range durability rejected")
	broken = s.craft.duplicate(true)
	broken.gear.instances.erase(spare)
	check(not Gear.valid_snapshot(broken,s.bag,s.weapon), "count and registry mismatch rejected")
	var unusual := State.new()
	unusual.trade_fn = Stock.trade
	unusual.bag = {"sword":1}
	unusual.craft = {"armor":"", "chests":{"bag":{"sword":1}, 7:{"bow":1}, Vector2(2.0,3.0):{"shield":1}}}
	Gear.migrate(unusual)
	check(Gear.valid_snapshot(unusual.craft,unusual.bag,unusual.weapon), "all archive-valid chest keys migrate without owner collision")
	check(Gear.items(unusual,"bag","sword").size() == 1 and Gear.items(unusual,"bag","sword","chest").size() == 1, "bag and named chest stay distinct")
	var missing := State.new()
	missing.trade_fn = Stock.trade
	missing.bag = {}
	missing.craft = {"armor":"hide_coat", "chests":{"home":{}}}
	Gear.migrate(missing)
	check(Gear.valid_snapshot(missing.craft,missing.bag,missing.weapon), "legacy selected items may be missing")
	check(Stock.trade(missing,{}, {"sword":1,"hide_coat":1}) and Gear.valid_snapshot(missing.craft,missing.bag,missing.weapon), "reacquired selected items get matching equipped identities")
	var withdraw := State.new()
	withdraw.trade_fn = Stock.trade
	withdraw.craft = {"armor":"", "chests":{"home":{"sword":1}}}
	Gear.migrate(withdraw)
	var stored: Array = Gear.items(withdraw,"home","sword")
	check(stored.size() == 1 and Gear.transfer(withdraw,"home",false,stored[0].id), "withdraw selected legacy weapon")
	check(Gear.valid_snapshot(withdraw.craft,withdraw.bag,withdraw.weapon) and withdraw.craft.gear.equipped_weapon == stored[0].id, "withdrawal reconciles selected weapon")
	var named := State.new()
	named.craft = {"armor":"", "chests":{"bag":{"sword":1}}}
	Gear.migrate(named)
	var in_named: Array = Gear.items(named,"bag","sword","chest")
	check(in_named.size() == 1 and Gear.transfer(named,"bag",false,in_named[0].id), "withdraw from chest named bag")
	check(named.bag.get("sword") == 1 and named.craft.chests["bag"].is_empty() and Gear.valid_snapshot(named.craft,named.bag,named.weapon), "named chest and bag remain separate through withdrawal")
	var graded := State.new()
	graded.bag = {"hide_coat@1":1}
	graded.craft = {"armor":"hide_coat", "chests":{"home":{}}}
	Gear.migrate(graded)
	check(Gear.valid_snapshot(graded.craft,graded.bag,graded.weapon) and not graded.craft.gear.equipped_armor.is_empty(), "legacy graded armor retains selected style")
	print("Gear checks: %d, failures: %d" % [checks,failures])
	quit(1 if failures else 0)
