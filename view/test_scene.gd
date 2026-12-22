extends SceneTree
## Synthetic scene fixtures only. No save slots, user data or application
## input are read. Use -- --capture for local art review on a real display.
const Field = preload("res://view/field.gd")
const State = preload("res://core/state.gd")
const World = preload("res://world/world.gd")
const Actors = preload("res://actors/actors.gd")
const Craft = preload("res://craft/craft.gd")
const Combat = preload("res://combat/combat.gd")
const Puzzles = preload("res://world/puzzles.gd")
const Catalog = preload("res://combat/catalog.gd")
const Encounter = preload("res://combat/encounters.gd")
const Entry = preload("res://view/grid.gd").Entry

var view := Field.new()
var s := State.new()
var globe := World.new()
var actors := Actors.new()
var craft := Craft.new()
var combat := Combat.new()
var snapshots := false
var failures := 0
var puzzle := Puzzles.new()
var collected := false
var room_pixels: Dictionary = {}

func _initialize() -> void:
	snapshots = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	call_deferred("_run")

func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)

func _run() -> void:
	root.add_child(view)
	view.bind(globe, actors, combat, craft, puzzle, _claimed)
	globe.configure(s)
	craft.start(s)
	combat.start(s)
	s.facing = Vector2.ONE.normalized()
	await _inspect("morning", globe.lookup("marcus"))
	_check(view.interaction_point(globe.lookup("marcus")).is_equal_approx(view.project(Vector2(-1, 1))), "NPC foot point")
	_check(view.interaction_point(globe.lookup("home")).is_equal_approx(view.project(Vector2(-5, 0)) + Vector2(-104, 50)), "door point")
	if snapshots:
		await _preview_silhouette()
	s.minute = 1310
	s.weather = "rain"
	s.flags.ritual = true
	s.flags.depths = {"restored":{1:true, 2:true, 3:true, 4:true, 5:true}}
	s.social.projects = {"inn":true, "kiln":true, "pantry":true}
	await _inspect("lanterns", globe.lookup("marcus"))
	s.weather = "clear"
	s.minute = 470
	s.pos = Vector2(-7.0, -1.0)
	await _inspect("roof", globe.lookup("home"))
	s.pos = Vector2(-2.0, 8.0)
	s.blocks = {
		Vector2i(-4, 8):["floor", "wall", "iron_beam", "roof"],
		Vector2i(-3, 8):["floor", "door", "iron_beam", "roof"],
		Vector2i(-2, 8):["floor"],
		Vector2i(-1, 8):["floor", "lantern"],
		Vector2i(-3, 9):["garden"],
		Vector2i(-2, 9):["campfire"],
	}
	s.craft.plots[Vector2i(-3, 9)] = {"stage":2, "wet":true}
	s.blocks[Vector2i(-4,9)] = ["garden"]
	s.blocks[Vector2i(-5,9)] = ["garden"]
	s.craft.plots[Vector2i(-4, 9)] = {"stage":2, "wet":false, "crop":"berry"}
	s.craft.plots[Vector2i(-5, 9)] = {"stage":2, "wet":true, "crop":"herb"}
	await _inspect("stack", {}, "wall", Vector2i(-2,7))
	s.blocks.clear()
	s.pos = Vector2(37,1)
	s.flags.eco = {"wards":{Vector2i(34,1):3}}
	s.blocks[Vector2i(37,3)] = ["flag"]
	s.social.sites = {Vector2i(37,3):{"workers":{"Rowan":"wood","Tam":"carrot","Birch":"guard"}}}
	await _inspect("workers")
	s.blocks.clear()
	s.weather = "snow"
	s.pos = Vector2(16, -2)
	var foe := Encounter.create(s, "fixture", Vector2(17,0), 0, "Green Slime")
	foe.active = true
	foe.tell_total = 1.0
	foe.tell = 0.28
	foe.radius = 1.6
	foe.target = s.pos
	s.battle.mobs.append(foe)
	s.battle.swing = 0.10
	s.battle.swing_total = 0.27
	s.battle.windup_total = 0.09
	await _inspect("risk")
	s.battle.hurt = 0.20
	foe.tell = 0.0
	foe.hurt = 0.16
	s.flags.reduced = true
	await _inspect("recoil")
	s.flags.reduced = false
	s.weather = "clear"
	for index in 7:
		s.region = index
		s.pos = Vector2(34 * index + 13, 1)
		combat.enter(s)
		var roster: Array = Catalog.HABITATS[index].duplicate()
		if Catalog.TITANS[index] != "":
			roster.append(Catalog.TITANS[index])
		for i in roster.size():
			var p := s.pos + Vector2(0.0, 2.5 if i % 2 == 0 else -2.5) + Vector2(i - 3, 0)
			var m := Encounter.create(s, "fixture%d" % i, p, index, roster[i])
			m.active = true
			s.battle.mobs.append(m)
		await _inspect("foes%d" % index)

	for place: String in ["home", "tavern", "shop", "dungeon0", "dungeon1", "dungeon2", "dungeon3", "dungeon4", "dungeon5", "dungeon6"]:
		if place == "tavern":
			s.social.inn = {"table":0,"server":"server","turns":0,"dirty":2,
					"pennants":{0:true, 1:true, 2:true, 3:true, 4:true, 5:true, 6:true}}
			s.cycle = 1
			s.chapter = 3
		s.mode = "room" if not place.begins_with("dungeon") else "dungeon"
		s.place = place
		s.region = int(place[-1]) if s.mode == "dungeon" else 0
		globe.configure(s)
		s.pos = globe.spawn()
		combat.enter(s)
		await _inspect(place, globe.lookup("exit"))
		if place == "dungeon0":
			await _signals()
	s.place = "strata"
	s.floor_no = 16
	s.region = World.strata_region(s.floor_no)
	globe.configure(s)
	s.pos = Vector2(globe.lookup("ledger").p) + Vector2.RIGHT
	await _inspect("ledger", globe.lookup("ledger"))
	_check(view._art._missing.is_empty(), "at least one missing atlas frame")
	print("Field rendering fixtures: %d failures, capture=%s" % [failures,snapshots])
	quit(int(failures > 0))

func _claimed() -> bool:
	return collected

func _near(id: String) -> bool:
	var point := globe.lookup(id)
	return not point.is_empty() and s.pos.distance_to(Vector2(point.p)) <= 2.1

func _sample(id: String) -> PackedByteArray:
	var here := Vector2(globe.lookup(id).p)
	s.pos = here + Vector2.RIGHT
	view.refresh(s, {}, "", Vector2i.ZERO, true, true)
	await RenderingServer.frame_post_draw
	var rendered := root.get_texture().get_image()
	var scale_px := Vector2(rendered.get_size()) / root.get_visible_rect().size
	var point := Vector2i((view.project(here) * scale_px).round())
	var rect := Rect2i(point - Vector2i(Vector2(12,16)*scale_px), Vector2i(Vector2(24,16)*scale_px))
	return rendered.get_region(rect).get_data()

func _signals() -> void:
	s.difficulty = 0
	s.near_fn = _near
	var sealed := PackedByteArray()
	if snapshots:
		var closed := await _sample("treasure")
		collected = true
		var opened := await _sample("treasure")
		collected = false
		_check(closed != opened, "Cache claim changed no visible pixels")
		sealed = await _sample("stairs")
	s.pos = Vector2(globe.lookup("shrine").p) + Vector2.RIGHT
	for i in 16:
		if puzzle.solved(s):
			break
		puzzle.act(s, "guide")
	_check(puzzle.solved(s), "Shrine fixture")
	if snapshots:
		var free := await _sample("stairs")
		_check(sealed != free, "Shrine completion changed no stair pixels")

func _preview_silhouette() -> void:
	# Match the title-to-builder regression: selecting the tile above the
	# character used to draw an invalid floor over the entire hood.
	s.blocks[Vector2i.ZERO] = ["floor"]
	s.blocks[Vector2i(-1,-1)] = ["floor"]
	view.refresh(s, {}, "", Vector2i.ZERO, true, false)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var scale_px := Vector2(image.get_size()) / root.get_visible_rect().size
	var foot := Vector2i((view.project(s.pos) * scale_px).round())
	var patch := Rect2i(foot - Vector2i(Vector2(7,58) * scale_px), Vector2i(Vector2(14,18) * scale_px))
	var baseline := image.get_region(patch).get_data()
	_check(baseline.size() > 0, "hero image patch")
	for sample: Array in [["floor",Vector2i(-1,-1),false], ["wall",Vector2i(1,1),true],
			["roof",Vector2i(2,2),true], ["lantern",Vector2i.ZERO,true]]:
		view.refresh(s, {}, sample[0], sample[1], sample[2], false)
		await RenderingServer.frame_post_draw
		var rendered := root.get_texture().get_image()
		_check(rendered.get_region(patch).get_data() == baseline, "preview over hero: " + sample[0])
		if sample[0] == "floor":
			_check(rendered.save_png("res://view/proof/overlap.png") == OK, "overlap screenshot")
	s.blocks.clear()

func _inspect(id: String, target: Dictionary = {}, build: String = "", cursor: Vector2i = Vector2i.ZERO) -> void:
	s.elapsed += 0.2
	var before := var_to_bytes([s.xp, s.bag, s.minute, s.blocks, s.visited, s.claimed, s.battle, s.pos])
	view.refresh(s, target, build, cursor, true, false)
	await process_frame
	await process_frame
	_check(view.unproject(view.project(s.pos)).distance_to(s.pos) < 0.001, id + " picking")
	var last := -INF
	var hero := 0
	for e: Entry in view._visible_rows:
		_check(last <= e.foot.y, id + " depth")
		last = e.foot.y
		if e.kind == Entry.Kind.HERO:
			hero += 1
	_check(hero == 1, id + " hero")
	_check(before == var_to_bytes([s.xp, s.bag, s.minute, s.blocks, s.visited, s.claimed, s.battle, s.pos]), id + " drawing changed state")
	if id.begins_with("foes") and id != "foes1":
		return
	if snapshots:
		await RenderingServer.frame_post_draw
		var output := "res://view/proof/" + id + ".png"
		var frame := root.get_texture().get_image()
		if id.begins_with("dungeon"):
			var checksum := hash(frame.get_data())
			_check(not room_pixels.has(checksum), "duplicate rendered dungeon " + id)
			room_pixels[checksum] = id
			_check(view._ground.cells[Vector2i(s.pos)].region == s.region, "stale cached dungeon region")
			print("%s room=%s region=%d frame=%d" % [id, view._ground._key, s.region, checksum])
		_check(frame.save_png(output) == OK, id + " capture failed")
