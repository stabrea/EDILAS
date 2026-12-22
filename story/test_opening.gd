extends SceneTree
## Story copy and unchanged progression, without reading or writing records.
const Story = preload("res://story/story.gd")
const State = preload("res://core/state.gd")
var checks := 0
var failures := 0
func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("OPENING FAIL ",message)
func _initialize() -> void:
	var story := Story.new()
	var s := State.new()
	story.start(s)
	var before := var_to_bytes([s.story,s.flags,s.bag,s.gold])
	var intro := story.panel(s,"intro")
	var body := str(intro.body).to_lower()
	check(body.contains("ward") and body.contains("haven"),"opening explains immediate danger")
	check(body.contains("hearth") and body.contains("grandmother"),"opening names immediate personal destination")
	check(body.contains("gate") and body.contains("wolves"),"opening grounds threat in people and place")
	check(body.length() < 420,"opening stays concise")
	check(story.target(s) == "home" and intro.rows[0].id == "close","opening retains target and action")
	check(var_to_bytes([s.story,s.flags,s.bag,s.gold]) == before,"reading opening is side-effect free")
	s.story.ember = true
	var ember := story.panel(s,"ember")
	var ember_body := str(ember.body).to_lower()
	check(ember_body.contains("water") and ember_body.contains("dust") and ember_body.contains("ward"),"hearth connects next steps to Haven's ward")
	check(ember_body.length() < 470,"hearth scene stays concise")
	check(story.target(s) == "well" and ember.rows[0].id == "close","old ember state keeps well target")
	s.story.water = true
	check(story.target(s) == "town0","old water state keeps Thomas target")
	s.story.arrivals[0] = true
	check(story.target(s) == "dungeon0","old arrival state keeps mine target")
	check(story.objective(s).contains("Crystal Dust"),"mine objective names the ward material")
	print("Opening ",checks," checks, ",failures," failures")
	quit(0 if failures == 0 else 1)
