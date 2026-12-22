extends SceneTree
## Reads only a committed synthetic fixture and a unique disposable QA folder.
const Archive = preload("res://core/archive.gd")
const Gear = preload("res://craft/gear.gd")
const Session = preload("res://core/session.gd")
var checks := 0
var failures := 0

func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL " + message)

func _initialize() -> void:
	quit(1)
	var folder := "gear_legacy_qa_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var db := Archive.new(folder)
	if DirAccess.dir_exists_absolute(db._directory):
		printerr("Disposable test folder already exists")
		return
	if DirAccess.make_dir_recursive_absolute(db._directory) != OK:
		printerr("Could not create disposable test folder")
		return
	var fixture := FileAccess.get_file_as_bytes("res://tests/fixtures/pre_gear_v1.edilas")
	var f := FileAccess.open(db._path(1,0), FileAccess.WRITE)
	if fixture.is_empty() or f == null or not f.store_buffer(fixture):
		printerr("Could not copy fixture to disposable folder")
		return
	f.close()
	var s = db.read_slot(1)
	expect(s != null, "pre-gear archive opens: " + db.error)
	if s == null:
		return
	expect(not s.craft.has("gear"), "fixture predates gear instances")
	var original_bag: Dictionary = s.bag.duplicate(true)
	var original_chests: Dictionary = s.craft.chests.duplicate(true)
	var session := Session.new()
	if session.craft == null:
		printerr("Session dependencies failed to initialize")
		return
	session.restore(s)
	s = session.s
	expect(s.craft.has("gear"), "restoring a legacy session migrates equipment")
	expect(s.bag == original_bag and s.craft.chests == original_chests, "migration preserves all container contents")
	expect(Gear.items(s,"bag","sword").size() == 2, "duplicate carried swords became separate instances")
	expect(Gear.items(s,"home","sword").size() == 1, "home chest sword remains in home chest")
	expect(Gear.items(s,Vector2i(10,10),"sword").size() == 1, "field chest sword stays at its coordinates")
	expect(Gear.items(s,Vector2i(11,10),"hide_coat").size() == 1, "second field chest retains armor")
	expect(not str(s.craft.gear.equipped_weapon).is_empty() and not str(s.craft.gear.equipped_armor).is_empty(), "equipped weapon and armor identified")
	expect(Gear.valid_snapshot(s.craft,s.bag,s.weapon), "migrated data matches all stock")
	var equipped: String = s.craft.gear.equipped_weapon
	s.craft.gear.instances[equipped].durability = 64
	expect(db.write(s), "migrated save writes: " + db.error)
	var loaded = Archive.new(folder).read_slot(1)
	expect(loaded != null, "migrated save reopens")
	if loaded != null:
		expect(loaded.bag == original_bag and loaded.craft.chests == original_chests, "reopened stock still matches old save")
		expect(int(loaded.craft.gear.instances[equipped].durability) == 64, "instance condition survives reload")
		expect(loaded.craft.gear.equipped_weapon == equipped and Gear.valid_snapshot(loaded.craft,loaded.bag,loaded.weapon), "equipped ID and registry survive reload")
	var new_game := Session.new()
	new_game.begin(2, 68720, 1)
	expect(new_game.s.craft.has("gear") and Gear.valid_snapshot(new_game.s.craft,new_game.s.bag,new_game.s.weapon), "new session creates a consistent gear registry")
	for file: String in DirAccess.get_files_at(db._directory):
		DirAccess.remove_absolute(db._directory.path_join(file))
	DirAccess.remove_absolute(db._directory)
	print("LEGACY GEAR: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))
