extends SceneTree
## Probe horizontal hoof planting on level ground, not just vertical contact.
const Stable=preload("res://pilgrimage3d/stable.gd")
const Session=preload("res://core/session.gd")
const Hero=preload("res://pilgrimage3d/hero.gd")
const Appearance=preload("res://actors/appearance.gd")
var checks:=0
var failed:=0
func check(ok:bool,detail:String)->void:
	checks+=1
	if not ok:
		if failed<10:printerr("FAIL hoof ",detail)
		failed+=1

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func track(a:Stable.Valehart,hz:int,speed:float,action:String,heading:float)->void:
	var contact:=[Vector3.INF,Vector3.INF,Vector3.INF,Vector3.INF]
	var peak:=0.
	var planted:=0
	var contacts:=0
	a.position=Vector3.ZERO
	a.rotation.y=heading
	a.pose(0.,0.,"idle")
	for n in 3*hz:
		var t:=float(n)/hz
		a.position=a.basis.z*speed*t
		a.pose(t,1.,action)
		for i in 4:
			var foot:=a._feet[i].global_transform*(Vector3.DOWN*.087)
			check(foot.y>-.0002,"no sinking")
			if absf(foot.y)>.00002:
				contact[i]=Vector3.INF
			elif not contact[i].is_finite():
				contacts+=1
				contact[i]=foot
			else:
				planted+=1
				peak=maxf(peak,foot.distance_to(contact[i]))
	print(action," ",hz,"Hz ",speed,"m/s contacts ",contacts," drift ",peak," m")
	check(peak<.0001,"stationary support at "+str(speed))
	check(planted>hz*2 and contacts>=8,"measurable repeated stance")

func run()->void:
	var a:=Stable.Valehart.new()
	root.add_child(a)
	a.configure(0)
	for hz in [30,60,120]:
		track(a,hz,5.535,"ride",0.)
		track(a,hz,1.8,"ride",.82)
		track(a,hz,3.15,"walk",-1.2)
	a.queue_free()
	var g:=Session.new()
	g.begin(1,1927,0)
	var s:=g.s
	s.pos=Vector2(0,4)
	var pen:=Stable.new()
	root.add_child(pen)
	var hero:=Hero.new()
	root.add_child(hero)
	hero.configure(Appearance.preset(0),false)
	hero.position=Vector3(0,0,4)
	for verb:String in ["adopt","feed","groom","ride"]:
		g.stable.act(s,"herd:%d:%d:%s"%[g.stable.herd(s).get("rev",0),s.day,verb])
	s.day+=1
	var count:=s.count("berry")
	var before:=g.stable.herd(s)
	check(before.ride and count>0,"mounted after dawn")
	var token:="herd:%d:%d:feed"%[before.rev,s.day]
	g.stable.act(s,token)
	g.stable.act(s,token)
	check(s.count("berry")==count-1 and before.fed[0]==s.day,"one ration per day")
	var seen_food:=false
	var seen_heart:=false
	for n in 96:
		hero.pose(s.elapsed,0.,"idle",0.)
		pen.sync(s,0.,false,hero,1./60.)
		check(pen._mounted,"care keeps the saddle")
		seen_food=seen_food or pen._food.visible
		seen_heart=seen_heart or pen._heart.visible
		for i in 2:
			var palm:=hero._hands[i].global_transform*Vector3(0,-.076,0)
			check(palm.distance_to(pen._reins[i].global_position)<.001,"rein follows palm")
	check(seen_food and seen_heart,"rider offers food and receives acknowledgement")
	check(not pen._food.visible and not pen._heart.visible,"care ends")
	hero.queue_free()
	pen.queue_free()
	await process_frame
	print("Hoof contact ",checks," checks, ",failed," failures")
	quit(int(failed!=0))
