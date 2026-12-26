extends SceneTree
## Exercise the presentation path with actual jobs, stops and turns.
const Session = preload("res://core/session.gd")
const Cast = preload("res://pilgrimage3d/ensemble.gd")
const Figure = preload("res://pilgrimage3d/figures.gd")
const Field = preload("res://view/field.gd")
var game := Session.new()
var cast := Cast.new()
var camera := Camera3D.new()
var field := Field.new()
var checks := 0
var failures := 0
var min_height := INF
var slide := 0.
var contact := 0.
var worst := ""
var lift := 0.
var min_ratio := INF

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	checks += 1
	if ok:return
	if failures<6:printerr("FAIL ",why)
	failures += 1

func inspect_actor(actor:Figure, sample:int) -> void:
	var h:=actor._head.global_position.y-actor.global_position.y
	min_height=minf(h,min_height)
	check(h>1.28 and actor._body.global_basis.y.y>.88,"upright working frame")
	check(actor.global_basis.is_conformal() and actor._body.global_basis.is_conformal(),"no vertical compression")
	if sample%19!=0:return
	var c:=actor.global_position+Vector3.UP*.84
	var d:=3.7 if sample%2==0 else 7.6
	for view in 8:
		camera.position=c+Vector3(0,.29*d,d).rotated(Vector3.UP,view*TAU/8.)
		camera.look_at(c)
		var top:=camera.unproject_position(actor._head.global_position)
		var base:=camera.unproject_position(actor.global_position)
		var ratio:=(base.y-top.y)*d/root.size.y
		min_ratio=minf(min_ratio,ratio)
		check(ratio>.83,"visible head-to-ground projection")

func walk(rate:int) -> void:
	cast.reset()
	var s:=game.s
	s.pos=Vector2(-2,1)
	var last_l:=Vector3.ZERO
	var last_r:=Vector3.ZERO
	var toe_l:=Vector3.ZERO
	var toe_r:=Vector3.ZERO
	var dt:=1./rate
	for i in range(6*rate):
		var t:=float(i)/rate
		# Rest, slow step, full stride, ninety-degree corner, stop, turn back.
		var z:=clampf(t-.5,0.,.5)*.29+clampf(t-1.,0.,1.3)*1.55
		var x:=clampf(t-2.3,0.,1.1)*1.32-clampf(t-4.2,0.,.9)*1.21
		cast._dt=dt
		cast._epoch+=1
		cast._clock=t
		cast._person(s,"escort","marcus",Vector2(x,z))
		var actor:Figure=cast._bodies.escort.actor
		inspect_actor(actor,i)
		var l:=actor._joints.foot_l.global_position
		var r:=actor._joints.foot_r.global_position
		var left:Vector3=actor._joints.foot_l.global_transform*Vector3(0,-.082,.197)
		var right:Vector3=actor._joints.foot_r.global_transform*Vector3(0,-.082,.197)
		lift=maxf(lift,maxf(l.y,r.y)-Figure.Stride.ANKLE)
		if i>0:
			var drift:=minf(l.distance_to(last_l),r.distance_to(last_r))
			contact=maxf(contact,minf(left.distance_to(toe_l),right.distance_to(toe_r)))
			check(absf(minf(left.y,right.y))<.002,"a supporting toe on the pavement")
			if drift>slide:
				slide=drift
				worst=str([rate,t])
		toe_l=left
		toe_r=right
		last_l=l
		last_r=r
	check(absf(last_l.y-Figure.Stride.ANKLE)<.002 and absf(last_r.y-Figure.Stride.ANKLE)<.002,"settled soles")
	check(absf(last_l.distance_to(last_r)-.272)<.04,"balanced stance after stopping")

func run() -> void:
	root.size=Vector2i(1280,720)
	root.add_child(cast)
	root.add_child(camera)
	camera.fov=57.
	game.begin(1,1927,0)
	field._world=game.world
	for rate in [30,60,120]:walk(rate)
	check(slide<.003,"one planted support boot through starts and corners "+str([slide,worst]))
	check(contact<.003,"planted toe drift "+str(contact))
	check(lift>.047,"swing clearance")
	cast.reset()
	cast.mobile_lighting=true
	var s:=game.s
	var baseline:=var_to_bytes([s.flags,s.social,s.story])
	for i in 360:
		s.elapsed=i/30.
		s.pos=Vector2(-.8+6.*sin(s.elapsed*.91),-.8+5.*cos(s.elapsed*.91))
		cast.sync(field,s,1./30.,i>=330,{})
		for who:Dictionary in game.world.atlas.residents:
			if cast._bodies.has(who.id):inspect_actor(cast._bodies[who.id].actor,i)
	check(var_to_bytes([s.flags,s.social,s.story])==baseline,"visuals leave saved progress intact")
	print("Upright residents ",checks," checks, ",failures," failures. Min head ",min_height," m, min projection ",min_ratio,", peak support drift ",slide," m at ",worst,", toe drift ",contact," m, lift ",lift," m")
	cast.free()
	camera.free()
	field.free()
	quit(int(failures>0))
