extends SceneTree
## False flags are accepted by archive validation and must not reveal landmarks.
const State = preload("res://core/state.gd")
const World = preload("res://world/world.gd")
const Map = preload("res://cartography/map.gd")

var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func _initialize() -> void:
	var s := State.new()
	var world := World.new()
	world.configure(s)
	var distant := {"id":"distant", "kind":"treasure", "region":0, "p":Vector2i(1000, 1000), "name":"Distant"}
	var nearby := {"id":"nearby", "kind":"treasure", "region":0, "p":Vector2i(1, 1), "name":"Nearby"}
	var rumor := {"id":"distant_town", "kind":"town", "region":0, "p":Vector2i(1000, 1001), "name":"Town"}
	world.anchors = [distant, nearby, rumor]
	s.visited = {"distant":false, "nearby":false, "distant_town":false}
	var panel := Map.new()
	panel._state = s
	panel._target = ""
	panel._chart.survey(s, world)
	panel._populate(world)
	check(distant not in panel._sites, "false surface landmark remains hidden")
	check(nearby in panel._sites and panel._status(nearby) == "In sight", "false nearby surface landmark remains in sight")
	check(rumor in panel._sites and panel._status(rumor) == "Rumor", "false town flag remains a rumor")
	s.visited["distant"] = true
	panel._populate(world)
	check(distant in panel._sites and panel._status(distant) == "Visited", "true surface landmark appears")
	s.mode = "shadow_field"
	s.flags = {"beyond":{"shadow_world":{"visited":{"distant":false, "nearby":false}}}}
	world.configure(s)
	world.anchors = [distant, nearby]
	panel._chart.survey(s, world)
	panel._populate(world)
	check(distant not in panel._sites, "false shadow landmark remains hidden")
	check(nearby in panel._sites and panel._status(nearby) == "In sight", "false nearby shadow landmark remains in sight")
	s.flags.beyond.shadow_world.visited.distant = true
	panel._populate(world)
	check(distant in panel._sites and panel._status(distant) == "Visited", "true shadow landmark appears")
	panel.free()
	print("False landmark flags: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
