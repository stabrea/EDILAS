extends SceneTree
const Campaign = preload("res://core/session.gd")
const Watch = preload("res://journey/contact.gd")
const Encounter = preload("res://pilgrimage3d/contact.gd")
const Archive = preload("res://core/archive.gd")

var game := Campaign.new()
var stage := Encounter.new()
var checks := 0
var errors := 0

func check(ok: bool, detail: String) -> void:
	checks+=1
	if not ok:
		printerr("FAIL skywatch ",detail)
		errors+=1

func _initialize() -> void:
	run.call_deferred()

func pulse(quiet: bool = false) -> void:
	Watch.tick(game.s)
	stage.sync(game.s,quiet)

func survey(world: int) -> void:
	game.begin(1,1927,1)
	check(game.cross("starport"),"launch")
	var s=game.s
	s.pos=Vector2(4,-1)
	if world>0:
		check(game.modules.expedition.act(s,"site:shuttle:%d:fly%d"%[s.day,world])=="close","fly")
	s.pos=Vector2(-4,-1.0)
	var data:Dictionary=game.modules.science.panel(s,"signal")
	Watch.offer(s,data)
	check(data.rows.any(func(q):return q.id=="skywatch:start")==bool(world),"offer visibility")

func exercise() -> void:
	var s:=game.s
	for index: int in 3:
		var target:=Watch.station(s)
		check(not target.is_empty(),"station name")
		check(not Watch.interact(s),"no remote trigger")
		if target.is_empty(): return
		var destination:=Vector2(game.world.lookup(target).p)
		destination.y=-1.0
		for i in 360:
			if absf(s.pos.x-destination.x)<.08: break
			game.step(1.0/60,{"move":s.pos.direction_to(destination)})
			pulse()
		check(Watch.in_reach(s),"reach "+target+" p="+str(s.pos))
		check(not Watch.objective(s).is_empty(),"readable cue")
		var ok:=Watch.interact(s)
		check(ok,"station pulse")
		pulse()
		check(stage.visible and not stage._drone.visible,"interception afterimage")
		check(not Watch.interact(s),"no double pulse")
		game.step(.45,{})
		pulse()

func snapshot() -> void:
	var s := game.s
	var archive:=Archive.new("memory_probe",true)
	var data:Dictionary={}
	for prop: String in archive._types:
		data[prop]=s.get(prop)
	var bytes:=archive._encode(s.slot,1,var_to_bytes(data))
	check(archive._envelope(bytes,s.slot),"valid archive")
	var copy:=archive._hydrate(bytes,s.slot)
	check(copy!=null,"read")
	if not copy: return
	check(not Watch.active(copy),"timers not persisted")
	check(copy.gold==s.gold and copy.flags.get(Watch.PAID,0)==s.flags.get(Watch.PAID,0),"pay persisted")
	game.restore(copy)

func run() -> void:
	root.add_child(stage)
	check(Watch.valid({}) and Watch.valid({Watch.PAID:1}),"legacy and paid")
	for value: Variant in [-2,0,3.1,"Skywatch",true,{},[]]:
		check(not Watch.valid({Watch.PAID:value}),"invalid flag")
	game.begin(1,2026,1)
	check(not Watch.start(game.s),"home remains safe")
	stage.sync(game.s,false)
	check(not stage.visible and stage.get_child_count()==0,"inactive allocations")
	survey(0)
	check(not Watch.start(game.s),"Haven orbit locked")
	survey(1)
	check(Watch.start(game.s),"accept by array")
	var s:=game.s
	check(not Watch.start(s),"no reset during encounter")
	check(Watch.station(s)=="telescope","Lys first")
	pulse()
	check(stage.visible and stage._drone.visible and stage._watcher.visible,"skywatch party")
	var count:=stage.find_children("*","MeshInstance3D",true,false).size()
	var initial:=stage._drone.transform
	for i in 20: pulse()
	check(stage._drone.transform==initial,"no elapsed time while paused")
	s.elapsed+=1
	pulse()
	check(stage._drone.transform!=initial,"incoming movement")
	pulse(true)
	var still:=[stage._drone.transform,stage._petals.transform,stage._shield.transform]
	s.elapsed+=1
	pulse(true)
	check(still==[stage._drone.transform,stage._petals.transform,stage._shield.transform],"reduced motion")
	s.elapsed+=2.6
	pulse()
	check(Watch.frame_for(s).alert,"last chance")
	var pay:=s.gold
	var vital:=s.hp
	s.elapsed+=1.4
	pulse()
	check(not Watch.active(s) and s.gold==pay and s.hp==vital and not s.flags.has(Watch.PAID),"retreat safe")
	s.elapsed+=1
	pulse()
	check(not stage.visible and not s.has_meta(Watch.ACTIVE),"retreat cleanup")
	check(Watch.start(s),"retry")
	snapshot()
	check(not Watch.active(game.s),"loaded survey inactive")
	for world: int in [1,2]:
		survey(world)
		for difficulty: int in [0,1,2]:
			s=game.s
			s.difficulty=difficulty
			s.pos=Vector2(-4,-1.0)
			var gold:=s.gold
			var old:=[s.hp,s.chapter,s.bag.duplicate(true),s.ending]
			check(Watch.start(s),"mission")
			exercise()
			check(not Watch.active(s),"ended")
			check(s.gold==gold+(Watch.FEE if difficulty==0 else 0),"once per day")
			check(old==[s.hp,s.chapter,s.bag,s.ending],"crew, story and gear untouched")
			check(Watch.valid(s.flags),"valid paper trail")
			check(stage.find_children("*","MeshInstance3D",true,false).size()==count,"reusable mesh pool")
			snapshot()
		s=game.s
		s.day+=1
		s.pos=Vector2(0,-1.0)
		var data:Dictionary=game.modules.expedition.panel(s,"telescope")
		Watch.offer(s,data)
		check(data.rows.any(func(q):return q.id=="skywatch:start"),"refractor offer")
		check(Watch.start(s),"next day from refractor")
		pay=s.gold
		exercise()
		check(s.gold==pay+Watch.FEE,"new day")
		s.pos=Vector2(-4,-1)
		check(Watch.start(s),"exit drill")
		game.leave()
		pulse()
		check(not stage.visible and not Watch.active(s) and not s.has_meta(Watch.ACTIVE),"leave safely")
	survey(1)
	s=game.s
	s.pos=Vector2(-4,-1)
	pay=s.gold
	check(Watch.start(s),"live shuttle approach")
	var total:=0
	for stop: Vector2 in [Vector2(0,-2),Vector2(4,-1),Vector2(-4,-1)]:
		var id:=Watch.station(s)
		for i in 126:
			var delta:Vector2=stop-game.s.pos
			if delta.length()<=0.1: break
			game.step(1.0/30,{"move":delta.normalized()})
			stage.sync(s,false)
			total+=1
		check(Watch.in_reach(s) and s.pos.distance_to(stop)<=.11,"move to "+id)
		if id!="":game.interact(game.world.lookup(id))
		for i in 20:
			game.step(1.0/30,{})
			stage.sync(s,false)
			total+=1
	print("Three moving contacts ",total," frames, ",s.gold-pay," gold")
	check(s.gold==pay+Watch.FEE and not Watch.active(s),"physical intercept")
	stage.queue_free()
	await process_frame
	print("Skywatch ",checks," checks, ",errors," failures, ",count," meshes")
	quit(1 if errors else 0)
