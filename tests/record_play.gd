extends SceneTree
## Capture a continuous run of the real app. All play goes through InputEvents.
## Do not attach this script to the release. It creates only a temporary test slot.
const Game = preload("res://main.gd")
var g := Game.new()
var fault := ""
var elapsed := 0
var held: Dictionary = {}

func _initialize() -> void:
	_run.call_deferred()

func _expect(ok: bool, why: String) -> bool:
	if not ok and fault == "":
		fault = why
		printerr("FAILED ", why, " at ",elapsed," panel ",g.stack, " location ",g.s.pos if g.s else "title")
	return ok

func _hold(frames: int) -> void:
	if fault:
		return
	for i in frames:
		await process_frame
		elapsed += 1

func _edge(code: Key, action: String, down: bool) -> void:
	if not down and not held.get(code,false):
		return
	if down and held.get(code,false) and g.controls.held(action):
		return
	_key(code,down)
	held[code] = down

func _key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func _tap(code: int, frames: int = 5) -> void:
	if fault:
		return
	_key(code,true)
	await _hold(2)
	_key(code,false)
	await _hold(frames)

func _select(pattern: String, frames: int) -> void:
	if fault:
		return
	var options := PackedStringArray()
	await _hold(frames)
	for i: int in g.folio.rows.size():
		var action: String = g.folio.rows[i].get_meta("id")
		options.append(action)
		if action.match(pattern):
			var goal := g.folio.rows[i]
			for j: int in g.folio.rows.size()+1:
				if root.gui_get_focus_owner() == goal:
					print("Frame ", elapsed, "   ", action)
					await _hold(12)
					await _tap(KEY_ENTER,7)
					return
				await _tap(KEY_DOWN,5)
			break
	_expect(false,"Missing "+pattern+" in "+str(options))

func _walk(code: Key, end: Vector2) -> void:
	if fault:
		return
	var dir := g.s.pos.direction_to(end)
	_key(code,true)
	for i in 150:
		await _hold(1)
		if (end-g.s.pos).dot(dir) <= 0.03:
			break
	_key(code,false)
	await _hold(4)
	_expect(g.s.pos.distance_to(end) < 0.26,"Walking to " + str(end))

func _use(id: String) -> void:
	if fault:
		return
	for i: int in g.targets.size():
		if g.target.id == id:
			print("Frame ",elapsed,"   use ",id)
			await _hold(18)
			await _tap(KEY_E)
			return
		await _tap(KEY_TAB,4)
	_expect(false,"Target "+id+" unavailable")

func _play() -> void:
	await _hold(12)
	await _tap(KEY_SHIFT)
	await _hold(145)
	await _tap(KEY_ENTER)
	await _select("slot:1",47)
	await _hold(75)
	await _tap(KEY_1)
	await _tap(KEY_ENTER)
	if not _expect(g.s != null and g.s.slot == 1 and g.s.difficulty == 0,"Start Story"):
		return
	print("World ",g.s.seed_value)
	await _select("close",217)
	await _hold(99)
	await _tap(KEY_M)
	_expect(g.atlas.visible,"Map")
	await _hold(100)
	await _tap(KEY_M)
	await _hold(32)
	await _walk(KEY_W,Vector2(-2,-2))
	await _walk(KEY_D,Vector2(-1,-3))
	await _use("tavern")
	if not _expect(g.s.place=="tavern","Enter the inn"):
		return
	await _hold(61)
	await _walk(KEY_W,Vector2(0,0))
	await _walk(KEY_D,Vector2(4,0))
	await _walk(KEY_W,Vector2(4,-2))
	await _use("stove")
	await _select("page:recipe:stew",68)
	await _select("make:stew:1:0:*",66)
	_expect(g.s.craft.finished == 1 and g.s.count("carrot") == 0,"Stew")
	await _hold(51)
	await _tap(KEY_ESCAPE)
	await _walk(KEY_S,Vector2(4,0))
	await _walk(KEY_A,Vector2(0,0))
	await _use("bar")
	await _select("page:list",63)
	await _select("bar:*:list:stew*",48)
	await _select("bar:*:seat:*",54)
	await _hold(79)
	await _tap(KEY_ESCAPE)
	await _hold(66)
	await _use("bar")
	await _select("bar:*:serve:stew*",64)
	_expect(g.s.social.inn.total == 1,"A happy guest")
	await _select("bar:*:wash:*",46)
	await _hold(36)
	await _tap(KEY_ESCAPE)
	await _walk(KEY_S,Vector2(0,4))
	await _use("exit")
	if not _expect(g.s.mode=="field","Return to Haven"):
		return
	await _walk(KEY_A,Vector2(-2,-2))
	await _walk(KEY_S,Vector2(0,0))
	await _hold(47)
	await _use("marcus")
	await _select("do:rematch:marcus",90)
	if not _expect(g.s.mode=="arena" and g.s.place=="marcus","Enter spar"):
		return
	var gold := g.s.gold
	await _hold(22)
	for i: int in 1100:
		if g.s.mode != "arena":
			break
		var a := g.s.arena
		var dx: float = a.bx-a.x
		var guard: bool = a.state == "tell" and a.until < 0.112
		if i%100==0:
			print("Fight ",i,"   distance ",dx,"  opponent ",a.life,"   attack ",a.attack_count," held ",g.controls.held("attack"))
		_edge(KEY_V,"guard",guard)
		_edge(KEY_D,"right",dx>34.0 and not guard)
		_edge(KEY_A,"left",dx< -34.0 and not guard)
		_edge(KEY_W,"up",i==24)
		_edge(KEY_F,"attack",not guard and i%24 < 19)
		await _hold(1)
	for code: int in held:
		_key(code,false)
	_expect(g.s.mode=="field" and g.s.gold == gold+40,"Spar victory")
	print("Frame ",elapsed,"   Spar reward ",g.s.gold-gold," gold   sales ",g.s.social.inn.today.paid," tips ",g.s.social.inn.today.tips)
	await _hold(166)

func _run() -> void:
	g.testing = true
	root.add_child(g)
	var dir := g.archive._directory
	if not dir.begins_with("user://test_") or DirAccess.dir_exists_absolute(dir):
		g.free()
		quit(2)
		return
	await _play()
	print("Movie run ", "FAIL" if fault else "PASS", " ",elapsed," frames in ",root.size)
	for i in 2:
		var path := dir.path_join("1.%d.edilas"%i)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	if DirAccess.dir_exists_absolute(dir):
		DirAccess.remove_absolute(dir)
	await g.music.shutdown()
	quit(1 if fault else 0)
