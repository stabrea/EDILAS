extends SceneTree
const Session = preload("res://core/session.gd")
var checks := 0
var failures := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("INVENTORY CATEGORY FAIL ",message)
func _initialize() -> void:
	var run := Session.new()
	run.begin(1,12345,1)
	var s = run.s
	check(s.trade({}, {"root_glaze@2":1,"mysterious_material":2}),"setup synthetic supplies")
	var p: Dictionary = run.craft.panel(s,"bag")
	check(p.get("filters",[]) == ["All","Food","Gear","Materials"],"four inline filters")
	var ids := {}
	for row: Dictionary in p.rows:
		ids[str(row.id)] = row
	check(ids.has("page:eat:root_glaze@2") and ids["page:eat:root_glaze@2"].get("category") == "Food","graded meal categorized")
	check(ids.has("eat:poultice") and ids["eat:poultice"].get("category") == "Food","poultice categorized")
	check(ids.has("page:uses:mysterious_material") and ids["page:uses:mysterious_material"].get("category") == "Materials","unknown supplies retained")
	var weapon_id: String = str(s.craft.gear.equipped_weapon)
	check(ids.has("gear-equip:"+weapon_id) and ids["gear-equip:"+weapon_id].get("category") == "Gear","individual equipment categorized")
	check(ids.has("page:recipes") and ids["page:recipes"].get("category","") == "","recipe shortcut always visible")
	check(int(s.bag.mysterious_material) == 2 and s.count("root_glaze@2") == 1,"opening panel is read-only")
	print("Inventory categories: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
