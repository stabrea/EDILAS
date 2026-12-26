extends SceneTree
## Exercise the chart with disposable in-memory worlds, independent of the display server.
const Atlas = preload("res://cartography/map.gd")
const Guide = preload("res://ui/guidance.gd")
const State = preload("res://core/state.gd")
const World = preload("res://world/world.gd")
var failures := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL atlas ", label)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var s := State.new()
	s.battle.aggro = false
	var world := World.new()
	var atlas := Atlas.new()
	root.add_child(atlas)
	await process_frame
	world.configure(s)
	var mine := world.lookup("dungeon0")
	s.pos = Vector2(mine.p) + Vector2.DOWN * 3
	atlas.open_map(s,world,"dungeon0","Old Mines",1.0,true)
	var directions := ["E","SE","S","SW","W","NW","N","NE"]
	for i: int in 8:
		var axis := Vector2.RIGHT.rotated(i*TAU/8.0)
		check(atlas._bearing(axis)==directions[i],"world bearing "+directions[i])
		check(atlas._basis().basis_xform(axis).normalized().is_equal_approx(axis),"chart direction "+directions[i])
	var at := atlas._matrix()*Vector2(mine.p)
	check((at-atlas._board.get_center()).is_equal_approx(Vector2.UP*102),"mine above south approach")
	check(atlas._hit(at)==mine,"mine selection")
	atlas._zoom(1.5,at)
	check((atlas._matrix()*Vector2(mine.p)).distance_to(at)<0.01 and atlas._hit(at)==mine,"zoom around mine")
	atlas.hide()
	atlas.open_map(s,world,"dungeon0","Old Mines",1.0)
	check(atlas._basis().x==Vector2(34,17) and atlas._basis().y==Vector2(-34,17),"legacy field projection")
	check(atlas._bearing(Vector2.UP)=="NE","legacy field bearing")
	atlas.hide()
	s.mode = "shadow_field"
	s.pos = Vector2.ZERO
	world.configure(s)
	atlas.open_map(s,world,"","",1.0,true)
	check(atlas._bearing(world.lookup("shadow_cache_north").p)=="N","north cache")
	check(atlas._bearing(world.lookup("shadow_cache_east").p)=="E","east cache")
	atlas.hide()
	s.mode = "dungeon"
	s.place = "dungeon0"
	world.configure(s)
	atlas.open_map(s,world,"","",1.0,true)
	check(atlas._basis().x.y==0.0 and atlas._bearing(Vector2.UP)=="N","dungeon stays north-up")
	atlas.hide()
	s.mode = "room"
	s.place = "home"
	s.story.ember = true
	check(Guide.cue(s,{},false).contains("bottom door"),"legacy return cue")
	s.flags.erase("lessons")
	check(Guide.cue(s,{},false,false,true).contains("well is east"),"original farmhouse")
	s.flags.erase("lessons")
	s.flags.southbank = true
	var hint := Guide.cue(s,{},false,true,true)
	check(hint.contains("front door") and hint.contains("well is northeast"),"Southbank return cue")
	check(Guide.cue(s,{},false,true,true).is_empty(),"return cue shown once")
	atlas.queue_free()
	await process_frame
	print("Atlas compass ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
