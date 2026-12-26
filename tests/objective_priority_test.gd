extends SceneTree
## Use the actual Haven layout and clock, with an in-memory journey.
const Session = preload("res://core/session.gd")
var game := Session.new()
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL objective ",label)

func walk(point: Vector2) -> void:
	var s := game.s
	s.facing = s.pos.direction_to(point)
	s.pos = Session.Body.move_safe(s,s.pos,point-s.pos)
	check(s.pos.distance_to(point) < 0.001,"walk to %s, reached %s" % [point,s.pos])

func order() -> Array:
	var choices := game.candidates().map(func(a: Dictionary) -> String: return a.id)
	print(game.s.pos," facing ",game.s.facing," ",choices)
	return choices

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	game.begin(1,1927,1,null,false) # Rehearse the original 1.2.2 preview street.
	var s := game.s
	walk(Vector2(0,2))
	walk(Vector2(-4,2))
	walk(Vector2(-4,2.15))
	check(order()==["home","workbench","lily"],"farmhouse first, bench and Lily still available")
	check(game.interact(game.candidates()[1])=="go:craft:recipes:workbench","next choice still opens bench")
	s.flags.pin = "lily"
	check(order()[0]=="lily","reachable map pin takes precedence")
	s.flags.pin = "well"
	check(order()[0]=="home","distant pin cannot obscure a reachable objective")
	s.flags.pin = ""
	walk(Vector2(-4,2.2))
	check(order()==["workbench","lily"],"outside reach, keep the normal order")
	walk(Vector2(-4,2))
	walk(Vector2(-4,2.15))
	game.interact(game.candidates()[0])
	check(s.place=="home","enter farmhouse")
	walk(Vector2(0,-3))
	walk(Vector2(2.1,-3))
	check(order()==["hearth","stove"],"hearth before stove")
	check(game.interact(game.candidates()[0])=="go:story:ember","collect ember")
	check(order()==["stove","hearth"],"release hearth after collecting ember")
	walk(Vector2(0,-3))
	walk(Vector2(0,3))
	game.interact(game.candidates()[0])
	check(s.mode=="field","leave by farmhouse door")
	walk(Vector2(-4,2))
	walk(Vector2(-4,2.15))
	check(order()[0]=="workbench","restore default priority when objective changes")
	walk(Vector2(0,2.15))
	walk(Vector2(0,0))
	walk(Vector2(3,0))
	walk(Vector2(3,-1))
	check(order()==["well","martha"],"well before Martha")
	check(game.interact(game.candidates()[0])=="go:story:water","collect water")
	check(order()[0]=="martha","release well after collecting water")
	walk(Vector2(-2,-1))
	walk(Vector2(-2,-2))
	walk(Vector2(-5,-2))
	walk(Vector2(-5,-3))
	walk(Vector2(-8,-3))
	walk(Vector2(-8,-4))
	walk(Vector2(-9,-5))
	check(order()==["town0","thomas","bush"],"hall and Thomas are both available")
	s.flags.pin = "thomas"
	check(order()[0]=="thomas","a pin distinguishes Thomas from the hall")
	s.flags.pin = ""
	walk(Vector2(-8,-4))
	walk(Vector2(-8,-3))
	walk(Vector2(-8,-4))
	check(order()==["thomas","bush","altar"],"Thomas can advance the hall objective")
	check(game.interact(game.candidates()[0])=="go:story:arrival:0","meet Thomas")
	check(order()[0]=="bush","release Thomas after meeting him")
	print("Objective priority ",checks," checks, ",failures," failures")
	quit(int(failures>0))
