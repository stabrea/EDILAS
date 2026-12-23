extends SceneTree
## Only disposable sessions. No profile writes or scene launches.
const Campaign = preload("res://core/session.gd")
const Watch = preload("res://journey/contact.gd")
const Encounter = preload("res://pilgrimage3d/contact.gd")
var game := Campaign.new()
var stage := Encounter.new()
var checks := 0
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		errors+=1
		printerr("FAIL alien pattern ",label)

func compare_flights() -> void:
	for station in 3:
		check(Watch.flight(1,station,1).is_equal_approx(Watch.flight(2,station,1)),"same station")
		check(Watch.flight(1,station,.5).distance_to(Watch.flight(2,station,.5))>1,"different approach")
		check(Watch.flight(1,station,.32).is_equal_approx(Watch.flight(1,station,.34)),"Lys holds")
		check(not Watch.flight(2,station,.32).is_equal_approx(Watch.flight(2,station,.34)),"Orison circles")
		for stop in [1,2]:
			var previous := Watch.flight(stop,station,0)
			for step in range(1,121):
				var at := Watch.flight(stop,station,step/120.0)
				check(at.is_finite() and at.y>1.0 and previous.distance_to(at)<.2,"continuous approach")
				previous=at

func sectors() -> int:
	var n := 0
	for pane in stage._sectors:
		if pane.visible: n+=1
	return n

func encounter(stop: int, difficulty: int) -> void:
	game.begin(1,1927,difficulty)
	check(game.cross("starport"),"launch")
	var s:=game.s
	s.pos=Vector2(4,-1)
	check(game.modules.expedition.act(s,"site:shuttle:%d:fly%d"%[s.day,stop])=="close","dock")
	s.pos=Vector2(-4,-1)
	check(Watch.start(s),"start")
	var gold := s.gold
	var w := Watch.frame_for(s)
	check(w.span==Watch.DURATION[difficulty],"window")
	for phase in 3:
		s.elapsed+=.84
		Watch.tick(s)
		stage.sync(s,false)
		check(stage._petals.visible==(stop==1) and stage._rings.visible==(stop==2),"distinct silhouettes")
		var at := Watch.flight(stop,w.order[phase],(s.elapsed-w.since)/w.span)
		check(stage._drone.position.is_equal_approx(at),"live position matches forecast")
		stage.sync(s,true)
		var pose := [stage._drone.transform,stage._rings.transform,stage._petals.transform]
		s.elapsed+=.22
		stage.sync(s,true)
		check(pose==[stage._drone.transform,stage._rings.transform,stage._petals.transform],"still")
		check(sectors()==phase,"progress before pulse")
		s.elapsed=w.since+w.span-1.0
		Watch.tick(s)
		check(Watch.objective(s).begins_with("Hurry"),"last chance")
		s.pos=Vector2(Watch.Crossings.TARGETS[w.order[phase]])+Vector2.DOWN
		check(Watch.objective(s).begins_with("Pulse"),"in reach")
		stage.sync(s,false)
		var hit := stage._drone.position
		check(Watch.interact(s) and w.hit.is_equal_approx(hit),"contact at shown position")
		stage.sync(s,false)
		check(sectors()==phase+1,"one lock per pulse")
	check(s.gold==gold+Watch.FEE and s.messages.back().contains("ice" if stop==1 else "rings"),"discovery")
	s.pos=Vector2(-4,-1)
	check(Watch.start(s),"practice")
	w=Watch.frame_for(s)
	s.pos=Vector2(Watch.Crossings.TARGETS[w.order[0]])+Vector2.DOWN
	check(Watch.interact(s),"first pulse")
	var missed: String = Watch.TITLES[w.order[1]]
	s.elapsed+=w.span+.01
	Watch.tick(s)
	stage.sync(s,true)
	check(w.retreat and sectors()==1 and s.messages.back().contains(missed),"missed relay stays dark")
	s.elapsed+=Watch.FLASH+.1
	Watch.tick(s)
	stage.sync(s,true)
	check(not stage.visible and not s.has_meta(Watch.ACTIVE),"cleanup")

func run() -> void:
	root.add_child(stage)
	compare_flights()
	for stop in [1,2]:
		for difficulty in 3: encounter(stop,difficulty)
	stage.queue_free()
	await process_frame
	print("Alien patterns ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)
