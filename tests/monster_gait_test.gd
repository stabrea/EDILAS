extends SceneTree
## Follow actual encounter movement through the rig and measure the pad under
## each paw, including the curved approach of a flanking wolf.
const State = preload("res://core/state.gd")
const Combat = preload("res://combat/combat.gd")
const Encounters = preload("res://combat/encounters.gd")
const Ensemble = preload("res://pilgrimage3d/ensemble.gd")
const Figure = Ensemble.Figure
const Anatomy = Figure.Monsters.Mammal
const PAWS := ["forepaw_l","forepaw_r","hindpaw_l","hindpaw_r"]
var actors := Ensemble.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	_run.call_deferred()

func check(ok:bool, detail:String) -> void:
	checks += 1
	if not ok:
		if failures < 10: printerr("FAIL monster gait ",detail)
		failures += 1

func _wolf(ward:bool=false) -> State:
	actors.reset()
	var s := State.new()
	Combat.new().start(s)
	s.mode = "field" if ward else "dungeon"
	s.day = 4
	s.minute = 1100
	s.story = {"arrivals":{0:true},"clears":{}}
	s.pos = Vector2(8,3.25)
	var m := Encounters.create(s,"wolf",Vector2(8,-3.25),0,"Wild Wolf")
	m.active = true
	m.side = -1
	m.cd = 8.
	s.battle.mobs.append(m)
	return s

func _pose(s:State,dt:float) -> Figure:
	var m:Dictionary = s.battle.mobs[0]
	var before := var_to_bytes(m)
	actors._epoch += 1
	actors._dt = dt
	actors._clock = s.elapsed
	actors._person(s,"enemy:wolf",m.kind,m.p,"",0.,m)
	check(before==var_to_bytes(m),"rendering preserves the encounter")
	return actors._bodies["enemy:wolf"].actor

func _sole(rig:Figure, i:int) -> Vector3:
	var joint:MeshInstance3D = rig._joints[PAWS[i]]
	var radius:float = Anatomy.WIDTH[rig._kind]*(1. if i<2 else 1.19)
	var pad:float = Anatomy.PAD[rig._kind]
	# Centre of the lowest ring of the large pad oval in the limb mesh.
	return joint.global_transform*Vector3(0,-.979*pad,.23*radius)

func _track(hz:int, mode:String) -> void:
	var s := _wolf(mode=="ward")
	var m:Dictionary = s.battle.mobs[0]
	m.chill = 8. if mode=="chill" else 0.
	m.titan = mode=="scaled"
	var dt := 1./hz
	var rig := _pose(s,0.)
	var stride := 4.*.277*float(Anatomy.HEIGHT.wolf)*rig.scale.z
	var floor_marks := [Vector3.INF,Vector3.INF,Vector3.INF,Vector3.INF]
	var floor_drift := 0.
	var fixed_samples := 0
	var previous := [-1.,-1.,-1.,-1.]
	var support := [Vector3.INF,Vector3.INF,Vector3.INF,Vector3.INF]
	var travel := 0.
	var periods := 0
	var total := 0.
	var peak := 0.
	var planted := 0
	for tick in roundi(hz*1.4):
		var last:Vector2 = m.p
		Encounters.tick(s,dt)
		s.elapsed += dt
		rig = _pose(s,dt)
		travel += last.distance_to(m.p)
		check(m.moving and m.get("warded",false)==(mode=="ward"),"pursuit "+mode)
		for i in 4:
			var pad := _sole(rig,i)
			var leg:MeshInstance3D = rig._joints[["wrist_l","wrist_r","shin_l","shin_r"][i]]
			var end := Vector3(0,-Anatomy.HEIGHT.wolf+Anatomy.PAD.wolf,0)-leg.position
			var ankle:Vector3 = rig._joints[PAWS[i]].global_position
			check((leg.global_transform*end).distance_to(ankle)<.0001,"connected ankle")
			check(pad.y>-.0001,"above ground")
			if absf(pad.y)>.00002:
				floor_marks[i] = Vector3.INF
			elif not floor_marks[i].is_finite():
				floor_marks[i] = pad
			else:
				fixed_samples += 1
				floor_drift = maxf(floor_drift,pad.distance_to(floor_marks[i]))
			if absf(pad.y)>.006:
				support[i] = Vector3.INF
			elif not support[i].is_finite():
				support[i] = pad
				if previous[i]>=0.:
					total += travel-previous[i]
					periods += 1
				previous[i] = travel
			else:
				planted += 1
				peak = maxf(peak,pad.distance_to(support[i]))
	var period := total/maxi(1,periods)
	print(mode," ",hz,"Hz travel ",travel," m, ",periods," cycles, ",period," m/cycle, drift within 6 mm ",peak," m, floor ",floor_drift," m")
	check(periods>=4 and planted>hz,"sustained support "+mode)
	check(absf(period-stride)<.025,"distance per footfall "+mode)
	check(peak<.008,"near-floor pad "+mode)
	check(fixed_samples>hz and floor_drift<.0001,"stationary support "+mode)
	check(absf(travel-(1.785 if mode in ["chill","ward"] else 3.57))<.001,"resolved distance "+mode)

func _advance(s:State) -> Figure:
	Encounters.tick(s,1./60.)
	s.elapsed += 1./60.
	return _pose(s,1./60.)

func _stop(cause:String) -> void:
	var s := _wolf()
	var m:Dictionary = s.battle.mobs[0]
	var rig := _pose(s,0.)
	for tick in 13:
		rig = _advance(s)
	var body:Dictionary = actors._bodies["enemy:wolf"]
	var distance:float = body.travel
	var position:Vector2 = m.p
	var feet:Array[Vector3] = []
	for i in 4:
		feet.append(_sole(rig,i))
	check(distance>.4,"approach before "+cause)
	_pose(s,0.)
	for i in 4:
		check(feet[i].distance_to(_sole(rig,i))<.0001,"same instant, same pose")
	if cause=="blocked":
		s.block_fn = func(_cell:Vector2i)->bool: return true
	else:
		m[cause] = 1.
	var breath := rig._body.position.y
	var breathed := false
	for tick in 36:
		rig = _advance(s)
		check(not m.moving and m.p==position and body.travel==distance,"no travel during "+cause)
		if tick==0: breath=rig._body.position.y
		breathed = breathed or absf(rig._body.position.y-breath)>.001
		for i in 4:
			var pad := _sole(rig,i)
			if feet[i].y<.0001:
				check(pad.distance_to(feet[i])<.0001,"pinned planted paw "+cause)
			check(absf(pad.y)<.0001,"all four paws down "+cause)
	check(breathed,"breathing during "+cause)
	s.block_fn = Callable()
	m.root = 0.
	m.stun = 0.
	m.chill = 2.
	rig = _advance(s)
	check(absf(body.travel-distance-1.275/60.)<.0001,"resume at chilled distance "+cause)
	m.p += Vector2.LEFT*2.
	_pose(s,1./60.)
	check(body.travel==0.,"no phantom steps after translation")
	for i in 4: check(absf(_sole(rig,i).y)<.0001,"replanted after translation")

func _charge(cancel:String) -> void:
	var s := _wolf(cancel=="dawn")
	var m:Dictionary = s.battle.mobs[0]
	m.p = s.pos+Vector2.UP*2.
	m.cd = 0.
	var rig := _advance(s)
	check(m.tell>0. and m.line,"committed lane")
	if cancel=="root": m.root=m.tell+1.
	var wound := false
	var reached := false
	while m.tell>.02:
		rig = _advance(s)
		wound = wound or rig._body.position.z<-.08
		reached = reached or rig._body.position.z>.16
	check(wound,"load before charge")
	check(reached==(cancel!="root"),"no lunge into a pin")
	if cancel=="dawn": s.minute=360
	for tick in 3: rig = _advance(s)
	var body:Dictionary = actors._bodies["enemy:wolf"]
	check((body.strike>0.)==cancel.is_empty(),"only a resolved charge plays contact "+cancel)
	if not cancel.is_empty():
		check(m.radius==0. and rig._body.position.z<=0.,"cancelled attack "+cancel)
	else:
		check(body.travel==0. and m.p.distance_to(s.pos)<.01,"lunge is not a walk")

func _run() -> void:
	root.add_child(actors)
	for hz in [30,60,120]:
		for mode:String in ["normal","chill","ward","scaled"]:
			_track(hz,mode)
	for cause:String in ["root","stun","blocked"]: _stop(cause)
	for cancel:String in ["root","dawn",""]: _charge(cancel)
	actors.free()
	print("Monster gait ",checks," checks, ",failures," failures")
	quit(int(failures>0))
