extends "res://tests/pilgrimage.gd"
## New record to served pennant, using only movement, visible commands and
## disposable saves. No scripted inventory, positions or forced sales.

func _initialize() -> void:
	if DirAccess.dir_exists_absolute("user://" + directory):
		quit(1)
		return
	run.begin(2,1927,1)
	s = run.s
	var ok := _serving()
	if not ok or error != "":
		printerr("KITCHEN WALK FAIL ",error," near ",s.pos," ",s.messages.slice(-3))
	else:
		print("KITCHEN WALK PASS seed %d, day %d. %d ticks, %.1f tiles, %d reloads. Served %d, gold %d, pennants %d." % [s.seed_value,s.day,ticks,traveled,reloads,s.social.inn.total,s.gold,s.social.inn.pennants.size()])
	_cleanup()
	quit(0 if ok and error=="" else 1)

func _gather(p: Vector2i) -> bool:
	if not _walk(p,1):
		return false
	for a: Dictionary in run.candidates():
		if a.kind=="resource" and a.p==p:
			var before := int(s.flags.kitchen.jars.get(0,0))
			run.interact(a)
			run.interact(a)
			return (s.flags.kitchen.jars.get(0)==before+1) or _fail("Gather grant failed")
	return _fail("Missing gathering spot")

func _serving() -> bool:
	if _choice("intro","close")!="close":
		return false
	if not _gather(Vector2i(8,3)) or not _gather(Vector2i(6,2)) or not _resume():
		return false
	if not _open("tavern","") or not _open("stove","go:craft:recipes:stove"):
		return false
	var link := false
	for row: Dictionary in run.craft.panel(s,"recipes:stove").rows:
		if row.id == "go:kitchen:table":
			link = true
	if not link:
		return _fail("Tasting table missing")
	if not _select("kitchen","table","begin:0:*") or not _select("kitchen","table","move:0:*") or not _resume():
		return false
	for op: String in ["move:2:*","move:1:*","finish:*","plate:*"]:
		if not _select("kitchen","table",op):
			return false
	if s.count("root_glaze@3")!=1 or s.flags.kitchen.jars[0]!=0 or s.count("carrot")!=0:
		return _fail("Plate, spice, carrot did not reconcile")
	if not _resume() or not _open("bar","go:social:tavern"):
		return false
	if not _select("social","tavern","page:list") or not _select("social","list","bar:*:list:root_glaze@3"):
		return false
	if not _select("social","tavern","bar:*:seat:*") or not _resume():
		return false
	if not _select("social","tavern","bar:*:serve:root_glaze@3") or not _resume():
		return false
	return (s.social.inn.total==1 and s.social.inn.stock.is_empty() and s.gold>90 and s.social.inn.get("pennants",{}).has(0)) or _fail("Missing signature order receipt")
