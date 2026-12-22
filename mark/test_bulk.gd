extends SceneTree
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
var total := 0
var failed := 0
func check(value: bool, name: String) -> void:
	total += 1
	if not value:
		failed += 1
		printerr("FAIL ",name)
func has_id(rows: Array, id: String) -> bool:
	for row: Dictionary in rows:
		if row.id == id: return true
	return false
func _initialize() -> void:
	var game := Session.new()
	game.begin(1,1972,1)
	var s = game.s
	s.level = 6
	s.mark.points = 18
	s.mark.mastery.sword = 5
	check(has_id(game.mark.panel(s,"sheet").rows,"page:stance:sword"),"eligible shortcut")
	s.mark.stances.sword = "sword1"
	check(not has_id(game.mark.panel(s,"sheet").rows,"page:stance:sword"),"chosen stance hidden")
	s.mark.stances.erase("sword")
	s.mark.mastery.sword = 4
	check(not has_id(game.mark.panel(s,"sheet").rows,"page:stance:sword"),"locked stance hidden")
	s.mark.mastery.sword = 5
	check(has_id(game.mark.panel(s,"stats").rows,"page:bulk"),"bulk entry")
	check(has_id(game.mark.panel(s,"bulk").rows,"page:allocate:str"),"bulk attribute selection")
	var choices: Array = game.mark.panel(s,"allocate:str").rows
	check(has_id(choices,"batch:str:5:18:0"),"explicit five")
	check(has_id(choices,"batch:str:10:18:0"),"explicit ten")
	check(has_id(choices,"batch:str:18:18:0"),"explicit all")
	game.mark.act(s,"batch:str:7:18:0")
	check(s.mark.points == 18 and not s.mark.stats.has("str"),"unoffered amount rejected")
	game.mark.act(s,"batch:str:10:18:0")
	check(s.mark.points == 8 and s.mark.stats.get("str") == 10,"exact spend")
	game.mark.act(s,"batch:str:10:18:0")
	check(s.mark.points == 8 and s.mark.stats.get("str") == 10,"stale retry rejected")
	game.mark.act(s,"batch:str:9:8:10")
	check(s.mark.points == 8 and s.mark.stats.get("str") == 10,"overspend rejected")
	game.mark.act(s,"batch:str:-1:8:10")
	check(s.mark.points == 8 and s.mark.stats.get("str") == 10,"negative rejected")
	game.mark.act(s,"batch:str:8:8:10")
	check(s.mark.points == 0 and s.mark.stats.get("str") == 18,"remaining spend")
	var second := Session.new()
	second.begin(2,1972,1)
	second.s.level = 6
	second.s.mark.points = 18
	second.mark.act(second.s,"batch:vit:10:18:0")
	check(second.s.max_hp == 120 and second.s.hp == 100,"bulk vitality rebuilds max health")
	var folder := "mark_bulk_"+Crypto.new().generate_random_bytes(12).hex_encode()
	var db := Archive.new(folder,true)
	check(db.write(s),"saved")
	var copy = Archive.new(folder,true).read_slot(1)
	check(copy != null and copy.mark.points == 0 and copy.mark.stats.get("str") == 18,"reload exact")
	print("Mark bulk ",total," checks ",failed," failures")
	quit(1 if failed else 0)
