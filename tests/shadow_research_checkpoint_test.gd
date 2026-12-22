extends SceneTree
## Positioned UI fixture with a disposable strict archive. This does not test a
## complete route through the Shadow World or represent a human playthrough.
const Game = preload("res://main.gd")
const Archive = preload("res://core/archive.gd")
var g := Game.new()
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func _initialize() -> void:
	_run.call_deferred()

func _frames(n: int = 3) -> void:
	for i: int in n:
		await process_frame

func _run() -> void:
	g.testing = true
	root.add_child(g)
	await _frames()
	var dir: String = g.archive._directory
	check(dir.begins_with("user://test_") and not DirAccess.dir_exists_absolute(dir), "disposable archive directory")
	g.archive = Archive.new(dir.trim_prefix("user://"), true)
	g.pages.archive = g.archive
	g.session.begin(1, 459317, 0)
	g._activate()
	var s = g.s
	var anchor: Dictionary = g.session.world.lookup("eldric")
	check(not anchor.is_empty(), "Eldric exists")
	if anchor.is_empty():
		await _finish(dir)
		return
	s.pos = g.session.safe_point(Vector2(anchor.p) + Vector2.DOWN)
	s.region = anchor.region
	check(s.near("eldric"), "positioned beside Eldric")
	var data: Dictionary = g.session.shadow_data()
	data.shards = 4
	for id: String in ["shadow_cache_east", "shadow_cache_west", "shadow_cache_north", "shadow_cache_south"]:
		data.claimed[id] = true
	check(g.archive.write(s), "initial archive accepted: " + g.archive.error)
	var before: float = g.session.beyond.bonus(s, "resistance")
	g._open("beyond:shadow_world")
	await _frames()
	var ids: Array = g.folio.rows.map(func(button: Button) -> String: return button.get_meta("id"))
	check(ids.has("shadow_research"), "research action exposed on rendered folio")
	g._select("shadow_research")
	check(data.studied and data.shards == 0, "dispatch consumes shards")
	check(is_equal_approx(g.session.beyond.bonus(s, "resistance"), before + 0.04), "dispatch grants resistance once")
	var restored = Archive.new(dir.trim_prefix("user://"), true).read_slot(1)
	check(restored != null, "checkpoint can be read from strict archive")
	if restored != null:
		check(restored.flags.beyond.shadow_world.studied and restored.flags.beyond.shadow_world.shards == 0, "checkpoint persisted without manual save")
		check(is_equal_approx(float(restored.flags.beyond.benefits.get("resistance",0.0)), before + 0.04), "checkpoint preserved resistance")
		g.session.restore(restored)
		g._activate()
		g._open("beyond:shadow_world")
		g._select("shadow_research")
		check(is_equal_approx(g.session.beyond.bonus(g.s, "resistance"), before + 0.04), "stale selection cannot award twice")
		var again = Archive.new(dir.trim_prefix("user://"), true).read_slot(1)
		check(again != null and is_equal_approx(float(again.flags.beyond.benefits.get("resistance",0.0)), before + 0.04), "reload after repeated selection stays once only")
	await _finish(dir)

func _finish(dir: String) -> void:
	await g.music.shutdown()
	g.queue_free()
	await _frames()
	if dir.begins_with("user://test_"):
		for copy: int in 2:
			var path := dir.path_join("1.%d.edilas" % copy)
			if FileAccess.file_exists(path):
				check(DirAccess.remove_absolute(path) == OK, "remove disposable archive generation")
		if DirAccess.dir_exists_absolute(dir):
			check(DirAccess.remove_absolute(dir) == OK, "remove disposable archive directory")
	print("Shadow research checkpoint | %d checks | %d failures" % [checks, failures])
	quit(1 if failures else 0)
