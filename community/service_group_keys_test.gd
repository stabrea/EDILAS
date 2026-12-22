extends SceneTree

## Real app and input map, isolated QA directory. One cooked helping is
## granted to reach two guests. Service uses keys and a real save/load.
const Game = preload("res://main.gd")
var app := Game.new()
var bad := false
var checks := 0
var directory := ""

func _initialize() -> void:
	_run.call_deferred()

func expect(ok: bool, where: String) -> bool:
	checks += 1
	if not ok and not bad:
		printerr("SERVICE FAIL  ",where,"  stack=",app.stack,"  pos=",app.s.pos if app.s else Vector2.ZERO,"  target=",app.target)
		bad = true
	return ok

func key(code: Key, down: bool) -> void:
	var input := InputEventKey.new()
	input.keycode = code
	input.physical_keycode = code
	input.pressed = down
	Input.parse_input_event(input)

func tap(code: Key) -> void:
	if bad:
		return
	key(code,true)
	await process_frame
	key(code,false)
	for j: int in 3:
		await process_frame

func pick(pattern: String) -> void:
	if bad:
		return
	var labels := PackedStringArray()
	for i: int in mini(9,app.folio.rows.size()):
		var action: String = app.folio.rows[i].get_meta("id")
		labels.append(action)
		if action.match(pattern):
			await tap(KEY_1 + i)
			return
	expect(false,"Missing shortcut %s from %s" % [pattern,labels])

func walk(code: Key, goal_x: float, goal_y: float) -> void:
	if bad:
		return
	var goal := Vector2(goal_x,goal_y)
	var dir := app.s.pos.direction_to(goal)
	key(code,true)
	for _step: int in 120:
		await process_frame
		if (goal-app.s.pos).dot(dir) < 0.03:
			break
	key(code,false)
	for _i: int in 3:
		await process_frame
	expect(app.s.pos.distance_to(goal)<0.27, "Walking to " + str(goal))

func use(id: String) -> void:
	if bad:
		return
	for i: int in app.targets.size():
		if app.target.id == id:
			await tap(KEY_E)
			return
		await tap(KEY_TAB)
	expect(false,"Missing nearby target " + id)

func journey() -> void:
	await tap(KEY_ENTER)
	await pick("slot:2")
	await pick("begin:0")
	if not expect(app.s != null and app.s.slot==2,"new record"):
		return
	await tap(KEY_ESCAPE)
	await walk(KEY_D,2,-2)
	await use("martha")
	if not expect(app.stack == ["social:npc:martha"],"Martha conversation"):
		return
	await pick("page:shop")
	var gold := app.s.gold
	var seeds := app.s.count("seed")
	var moment := app.s.elapsed
	await pick("cash:*:buy:seed:*")
	expect(app.s.count("seed")==seeds+1 and app.s.gold==gold-15, "seed paid once")
	expect(app.s.elapsed==moment,"clock paused in shop")
	await tap(KEY_ESCAPE)
	expect(app.stack == ["social:npc:martha"],"back to Martha")
	await tap(KEY_ESCAPE)
	expect(not app.paused(),"return to field")
	await walk(KEY_A,0,0)
	await walk(KEY_W,-2,-2)
	await walk(KEY_D,-1,-3)
	await use("tavern")
	if not expect(app.s.place=="tavern","enter inn"):
		return
	await walk(KEY_W,0,0)
	await walk(KEY_D,4,0)
	await walk(KEY_W,4,-2)
	await use("stove")
	await pick("page:recipe:stew")
	await pick("make:stew:1:0:*")
	expect(app.s.count("carrot")==0 and app.s.craft.finished==1,"kitchen debit")
	await tap(KEY_ESCAPE)
	await walk(KEY_S,4,0)
	await walk(KEY_A,0,0)
	await use("bar")
	await pick("page:list")
	await pick("bar:*:list:stew*")
	await pick("bar:*:seat:*")
	expect(app.s.social.inn.table==0 and app.s.social.inn.stock.size()==1,"seat Nell")
	# Add one prepared helping to the disposable fixture, then use only keys.
	var dish: String = app.s.social.inn.stock.keys()[0]
	app.s.bag[dish] = 1
	await pick("page:list")
	await pick("bar:*:list:stew*")
	await pick("bar:*:seat:*")
	expect(app.s.social.inn.waiting.size()==1 and app.s.social.inn.waiting[0].patron!=0,"second named guest")
	await pick("bar:*:attend:0")
	expect(app.s.social.inn.table!=0 and app.s.social.inn.waiting[0].patron==0,"switch guest")
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	await pick("page:quit")
	await pick("save_quit")
	if not expect(app.s==null and app.stack.is_empty(),"save and return"):
		return
	expect(app.archive.occupied(2) and not app.archive.occupied(1) and not app.archive.occupied(3),"slot isolation")
	await tap(KEY_ENTER)
	await pick("load:2")
	if not expect(app.s!=null and app.s.place=="tavern" and app.s.social.inn.table!=0 and app.s.social.inn.waiting.size()==1 and app.s.social.inn.waiting[0].patron==0, "resume two orders"):
		return
	await use("bar")
	await pick("bar:*:attend:0")
	expect(app.s.social.inn.table==0,"switch back to Nell")
	await pick("bar:*:serve:stew*")
	expect(app.s.social.inn.table!=0 and app.s.social.inn.waiting.is_empty(),"second guest promoted")
	await pick("bar:*:serve:stew*")
	await pick("bar:*:wash:*")
	var ledger: Dictionary = app.s.social.inn
	expect(ledger.dirty==0 and ledger.stock.is_empty() and ledger.total==2,"service settled once")
	expect(app.s.gold==gold-15+ledger.today.paid+ledger.today.tips, "receipt")
	await pick("page:notes")
	await pick("page:notes:nell")
	var wood := app.s.count("wood")
	await pick("letter:nell:1")
	expect(ledger.get("answers",{}).get("nell",-1)==1 and app.s.count("wood")==wood-4,"hang Nell's lamp")
	for i: int in 3:
		await tap(KEY_ESCAPE)
	await tap(KEY_H)
	expect(app.stack==["social:town"],"community")
	await pick("page:friends")
	await pick("page:friend:martha")
	expect(app.s.social.bonds.martha==20 and app.s.social.inn.total==2, "ledger without repeat greeting or sale")
	if not bad:
		print("SERVICE day=",app.s.day, " record=",app.s.slot," seed=",app.s.seed_value," paid=",ledger.today.paid," tips=",ledger.today.tips," final_gold=",app.s.gold)

func _run() -> void:
	if AudioServer.get_driver_name() != "Dummy":
		app.free()
		quit(2)
		return
	app.testing = true
	root.add_child(app)
	for _i: int in 3:
		await process_frame
	directory = app.archive._directory
	if not directory.begins_with("user://test_") or DirAccess.dir_exists_absolute(directory):
		app.free()
		quit(2)
		return
	await journey()
	app.free()
	# Dummy audio runs on wall time, independently of the accelerated frame clock.
	OS.delay_msec(350)
	await create_timer(.5).timeout
	for suffix: int in 2:
		var path := directory.path_join("2.%d.edilas" % suffix)
		if FileAccess.file_exists(path):
			expect(DirAccess.remove_absolute(path)==OK, "fixture file")
	if DirAccess.dir_exists_absolute(directory):
		expect(DirAccess.remove_absolute(directory)==OK, "fixture folder")
	print("SERVICE keyboard checks=",checks," failures=",int(bad))
	quit(int(bad))