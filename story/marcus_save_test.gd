extends SceneTree
## Real Session + strict archive, in a new disposable save directory.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
var failures := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAILED ", label)

func _initialize() -> void:
	var folder := "marcus_test_" + Crypto.new().generate_random_bytes(12).hex_encode()
	var archive := Archive.new(folder, true)
	var game := Session.new()
	game.begin(1, 459317, 0)
	var s = game.s
	s.chapter = 3
	s.unlocked = 2
	s.flags.injured = true
	s.story.arrivals[0] = true
	s.story.arrivals[1] = true
	s.story.clears[0] = true
	s.story.clears[1] = true
	s.pos = Vector2(game.world.lookup("marcus").p)
	check(game.near("marcus"), "reachable Marcus anchor")
	check(game.story.interact(s, "marcus") == "go:story:marcus_watch", "opening scene")
	check(game.story.act(s, "watch:people") == "page:marcus_watch", "choice")
	check(archive.write(s), "write choice " + archive.error)
	var restored = archive.read_slot(1)
	check(restored != null, "read choice")
	if restored == null:
		quit(1)
		return
	game.restore(restored)
	s = game.s
	check(s.story.marcus_watch == "people" and s.social.bonds.marcus == 50, "restore choice and bond")
	game.story.act(s, "watch:people")
	check(s.social.bonds.marcus == 50, "duplicate choice")
	s.chapter = 5
	s.unlocked = 4
	s.story.arrivals[4] = true
	check(game.story.interact(s, "marcus") == "go:story:marcus_watch", "later visit")
	check(game.story.act(s, "watch:listen") == "page:marcus_watch", "hear follow-up")
	check(archive.write(s), "write follow-up " + archive.error)
	restored = Archive.new(folder, true).read_slot(1)
	check(restored != null, "read follow-up")
	if restored == null:
		quit(1)
		return
	game.restore(restored)
	s = game.s
	game.story.act(s, "watch:listen")
	check(s.story.marcus_watch_heard and s.social.bonds.marcus == 100, "restore and no duplicate")
	for copy: int in 2:
		var path := archive._path(1, copy)
		if FileAccess.file_exists(path):
			check(DirAccess.remove_absolute(path) == OK, "remove test generation")
	check(DirAccess.remove_absolute(archive._directory) == OK, "remove test folder")
	print("MARCUS SAVE  %d checks  %d failures" % [checks, failures])
	quit(1 if failures else 0)
