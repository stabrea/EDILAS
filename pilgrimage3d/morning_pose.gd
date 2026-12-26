extends RefCounted
## The feet return to the ordinary actor origin at the end of both actions.
const Day=preload("res://journey/haven_day.gd")
const State=preload("res://core/state.gd")
const Loft=preload("res://pilgrimage3d/home_loft.gd")

static func apply(hero:Node3D,s:State,quiet:bool)->void:
	if not Day.at_home(s):return
	var waking:=Day.elapsed(s,"rise_at")
	var dressing:=Day.elapsed(s,"dress_at")
	if Day.linen(s):
		hero._weapon.visible=false
		hero._cape.visible=false
		hero._scarf.visible=false
	if quiet:return
	if waking<Day.RISE:
		var sit:=smoothstep(1.65,3.65,waking)
		var swing:=smoothstep(2.84,4.83,waking)
		var stand_up:=smoothstep(4.79,6.24,waking)
		var ready:=smoothstep(5.84,Day.RISE,waking)
		var lift:=sin(PI*smoothstep(4.58,6.3,waking))
		var x:=lerpf(-5.,-4.62,swing)+.62*stand_up
		hero.position=Vector3(x,Loft.TOP,lerpf(-3.27,-3.,swing))
		hero.rotation.y=PI*.5*swing*(1.-ready)+.10*sin(2.8*waking)*sin(sit*PI)
		hero._root.rotation=Vector3.ZERO
		hero._root.position=Vector3(0,lerpf(.697,.92,stand_up),.13*lift)
		hero._body.rotation=Vector3(-1.52*(1.-sit)+.34*lift,-.17*sin(swing*PI),.11*sin(sit*PI))
		hero._head.rotation=Vector3(.14-.17*lift,.14*sin(waking*1.62),-.12*(1.-sit))
		for i in 2:
			var side:=1. if i else -1.
			hero._thighs[i].rotation=Vector3(-1.42*(1.-stand_up)-.12*sin(swing*PI)*side,0,.13*side)
			hero._knees[i].rotation=Vector3(.11+1.45*swing*(1.-stand_up)+.59*lift,0,0)
			hero._feet[i].rotation=Vector3(-.09-.34*lift,0,0)
			hero._shoulders[i].rotation=Vector3(-.23*(1.-sit)-1.05*sin(PI*smoothstep(.72,3.42,waking))-.37*lift,0,side*(.17+.24*lift))
			hero._elbows[i].rotation=Vector3(-.23-.87*sin(PI*smoothstep(1.,4.,waking)),0,0)
	if dressing<Day.BUTTON:
		var reach:=smoothstep(.05,1.28,dressing)*(1.-smoothstep(3.14,4.8,dressing))
		var pull:=sin(PI*smoothstep(1.2,3.5,dressing))
		var clasp:=sin(PI*smoothstep(3.2,5.64,dressing))
		hero._body.rotation.x+=.18*reach-.12*pull
		hero._head.rotation.x+=.32*reach-.56*pull+.25*clasp
		hero._weapon.visible=false
		for i in 2:
			var side:=1. if i else -1.
			hero._shoulders[i].rotation=Vector3(-1.09*reach-.74*pull-.52*clasp,side*(-.28*reach+.31*pull),side*(.23+.58*pull))
			hero._elbows[i].rotation=Vector3(-.17-.51*reach-1.05*pull-1.86*clasp,0,-side*.51*clasp)

# Align to the actual step beneath the boot instead of supporting both
# feet on a single platform. Rotate the shins into the new ankle locations.
static func tread(hero:Node3D,s:State)->void:
	if not s.flags.get("southbank",false) or s.mode!="room" or s.place!="home":return
	if s.pos.x>-.4 or s.pos.y>.8:return
	var base:=Loft.height(s.pos)
	for i in 2:
		var foot:Node3D=hero._feet[i]
		var point:=foot.global_position
		var change:=clampf(Loft.height(Vector2(point.x,point.z))-base,-.115,.115)
		if absf(change)<.0005:continue
		var knee:Node3D=hero._knees[i]
		var thigh:Node3D=hero._thighs[i]
		var ankle:=point+Vector3.UP*change
		var a:=thigh.global_position
		var d:=a.distance_to(ankle)
		var u:=a.direction_to(ankle)
		var f:=hero.global_basis.z
		var bend:=(f-u*f.dot(u)).normalized()
		var upper:=knee.global_position.distance_to(a)
		var lower:=point.distance_to(knee.global_position)
		var length:=clampf(d,.20,upper+lower-.0001)
		var along:=(upper*upper-lower*lower+length*length)/(2.*length)
		var joint:=a+u*along+bend*sqrt(maxf(0.,upper*upper-along*along))
		var original:=foot.global_basis
		thigh.global_basis=Basis(Quaternion(a.direction_to(knee.global_position),a.direction_to(joint)))*thigh.global_basis
		var k:=knee.global_position
		knee.global_basis=Basis(Quaternion(k.direction_to(foot.global_position),k.direction_to(ankle)))*knee.global_basis
		foot.global_basis=original
