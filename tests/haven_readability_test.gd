extends SceneTree

const Game = preload("res://main.gd")
const Controls = preload("res://ui/controls.gd")
const Body = preload("res://combat/space.gd")
var errors := 0
var pickups := 0

func expect(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		printerr("FAIL ",label)

func _initialize() -> void:
	run.call_deferred()

func reach(game: Node, id: String) -> bool:
	var start := Vector2i(game.s.pos.round())
	var pending: Array[Vector2i] = [start]
	var parents: Dictionary = {start:start}
	var dest: Vector2 = game.session.world.lookup(id).p
	var at := start
	var cursor := 0
	while cursor < pending.size() and cursor < 1500:
		at = pending[cursor]
		cursor += 1
		if Vector2(at).distance_to(dest) <= 2.25: break
		for step: Vector2i in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]:
			var next := at+step
			if not parents.has(next) and Body.fits(game.s,Vector2(next)):
				parents[next] = at
				pending.append(next)
	if Vector2(at).distance_to(dest) > 2.25: return false
	var route: Array[Vector2i] = []
	while at != start:
		route.push_front(at)
		at = parents[at]
	for p in route:
		for tick in 100:
			if game.s.pos.distance_to(Vector2(p)) < 0.06: break
			game.session.step(1.0/60,{"move":game.s.pos.direction_to(Vector2(p))})
		if game.s.pos.distance_to(Vector2(p)) >= 0.10: return false
	for entry: Dictionary in game.session.candidates():
		if entry.id == id:
			game.session.interact(entry)
			return true
	return false

func run() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(1)
		return
	var game := Game.new()
	game.testing = true
	root.add_child(game)
	game.session.begin(1,1927,1)
	game._activate()
	game.set_physics_process(false)
	game._render(0)
	expect(game.hud._held_art != null,"held weapon has HUD art")
	game.hud._held.pressed.emit()
	expect(game.stack.back() == "craft:bag" and str(game.folio._source_data.body).contains("In hand: Sword"),"HUD opens existing pack with wielded sword")
	game._resume()
	game._open("root:guide")
	expect(game.folio._source_data.body.length()<130,"short handbook opening")
	game._select("page:guide_notes")
	expect(game.stack.back()=="root:guide_notes","optional field notes")
	game._resume()
	game.session.berries_picked.connect(func(_point: Vector2i) -> void: pickups += 1)
	var bush := {"id":"bush","kind":"resource","p":Vector2i(1,6)}
	game.s.pos=Vector2(0,6)
	var count: int = game.s.count("berry")
	game.session.interact(bush)
	expect(game.s.count("berry")>count and pickups==1,"successful berry harvest emits once")
	game.session.interact(bush)
	expect(pickups==1,"empty bush emits no berries")
	game.session.begin(1,1927,1)
	game._activate()
	expect(reach(game,"town0") and game.s.story.arrivals.has(0),"walk from Haven spawn to hall")
	expect(reach(game,"dungeon0") and game.s.mode=="dungeon" and game.s.floor_no==1,"walk directly from hall into Old Mines F1")
	game._open("root:settings")
	var before: int = game.controls.dungeon_view
	game._select("dungeon_view")
	var settings := Controls.new()
	settings.path=game.controls.path
	settings.load_config()
	expect(settings.dungeon_view==(before+1)%3,"camera choice persists via Settings")
	game._resume()
	game._render(0)
	var grid = game.field._grid
	expect(grid.zoom>=2.0 and grid.size.y>=192,"navigation budget")
	expect(grid.unproject(grid.project(game.s.pos)).distance_to(game.s.pos)<0.001,"zoomed pointer projection")
	await game.music.shutdown()
	game.queue_free()
	await create_timer(.3).timeout
	print("Haven readability failures ",errors)
	quit(1 if errors else 0)
