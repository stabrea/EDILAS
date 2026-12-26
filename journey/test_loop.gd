extends SceneTree
## Command-level traversal. No grant, teleport, state patch or UI assumption.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
var game := Session.new()
var archive: Archive
var failures := 0
var steps := 0

func _check(value: bool, detail: String) -> bool:
	if not value:
		failures += 1
		printerr("FAIL ",detail)
	return value

func _walk(point: Vector2) -> bool:
	for frame: int in 240:
		if game.s.pos.distance_to(point) < 0.1:
			return true
		game.step(1.0 / 60, {"move":game.s.pos.direction_to(point)})
		steps += 1
	return _check(false,"Path blocked near %s on way to %s" % [game.s.pos,point])

func _use(id: String) -> String:
	for entry: Dictionary in game.candidates():
		if entry.id == id:
			return game.interact(entry)
	_check(false,"Missing action %s at %s" % [id,game.s.pos])
	return ""

func _save_resume() -> bool:
	if not _check(archive.write(game.s),"Save at %s" % game.s.pos):
		printerr(archive.error)
		return false
	var restored := archive.read_slot(2)
	if not _check(restored != null,"Restore slot 2"):
		printerr(archive.error)
		return false
	var player := Session.new()
	player.restore(restored)
	_check(player.s.pos == game.s.pos and player.s.minute == game.s.minute, "Position and minute preserved")
	_check(player.s.flags.eco == game.s.flags.eco and player.s.depleted == game.s.depleted, "Ecology persisted")
	_check(player.s.bag == game.s.bag and player.s.craft == game.s.craft, "Meal state persisted")
	game = player
	return true

func _loop() -> void:
	game.begin(2,1927,1)
	if not _walk(Vector2(0,5)) or not _walk(Vector2(4,5)):
		return
	if not _check(_use("fish") == "go:eco:fish", "Millpond in reach"):
		return
	game.eco.act(game.s,game.eco.panel(game.s,"fish").rows[0].id)
	if not _save_resume():
		return
	if not _check(_use("fish") == "go:eco:fish", "Cast resumes at water"):
		return
	for i: int in 5:
		var move := ""
		for row: Dictionary in game.eco.panel(game.s,"fish").rows:
			if row.id.begins_with("line:") and not row.detail.contains("escapes"):
				move = row.id
				break
		if not _check(move != "", "A safe move exists"):
			return
		if game.eco.act(game.s,move) == "close":
			break
	if not _check(game.s.count("fish") == 1 and game.s.flags.eco.log.trout.caught == 1,"One trout"):
		return
	if not _walk(Vector2(0,5)) or not _walk(Vector2(0,4)):
		return
	if not _check(_use("campfire").begins_with("go:craft:recipes"), "Fire within reach"):
		return
	var cook: String = game.craft.panel(game.s,"recipe:camp_fish").rows[0].id
	game.craft.act(game.s,cook)
	var meal := ""
	for key: String in game.s.bag:
		if key.begins_with("camp_fish"):
			meal = key
	if not _check(game.s.count("fish") == 0 and meal != "", "Grilled trout"):
		return
	var eat: String = game.craft.panel(game.s,"eat:" + meal).rows[0].id
	game.craft.act(game.s,eat)
	_check(game.s.craft.buffs.has("Heart"), "Food buff")
	# Take the lane outside the garden, around the apron to the new front door.
	for point:Vector2 in [Vector2(0,5),Vector2(-7,5),Vector2(-7,14),Vector2(-7,22),Vector2(3,22)]:
		if not _walk(point):return
	_use("tavern")
	if not _check(game.s.mode == "room" and game.s.place == "tavern", "Through the tavern door"):
		return
	if not _save_resume():
		return
	_use("exit")
	_check(game.s.mode == "field" and game.s.craft.buffs.has("Heart"),"Return with food buff")
	_check(game.eco.depleted(game.s,Vector2i(4,6)), "No duplicate millpond catch after transition")
	print("Route   millpond > save and reload > trout > campfire > tavern > save and reload > Haven")
	print("Frames ",steps,"   day ",game.s.day,"   minute ",game.s.minute,"   catch ",game.s.flags.eco.log,"   meal ",game.s.craft.buffs)

func _initialize() -> void:
	var folder := "eco_loop_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	var scope := "user://" + folder
	if DirAccess.dir_exists_absolute(scope):
		quit(1)
		return
	archive = Archive.new(folder)
	_loop()
	# Only the unique disposable namespace created by this process.
	for copy: int in 2:
		var file := scope.path_join("2.%d.edilas" % copy)
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	if DirAccess.dir_exists_absolute(scope):
		DirAccess.remove_absolute(scope)
	print("ECOLOGY LOOP ", failures, " failures")
	quit(0 if failures == 0 else 1)
