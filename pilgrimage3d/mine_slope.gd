extends Node3D
## The mouth looks down -Z. Each bay is a solid piece of the same
## inclined gallery, independently removable from the camera sightline.
const Walk=preload("res://world/mine_walk.gd")
const Foundry=preload("res://pilgrimage3d/dungeon_fittings.gd")
const RAIL=preload("res://pilgrimage3d/dungeon_dressing.gd").HALF_GAUGE
const TOP:=-1.55
const TOE:=-10.50
# The outer edge of the 1.2 m exit landing, at F1 y=10.6.
const LANDING:=-11.4
const BAYS:=5
const RUN:=(TOP-TOE)/BAYS
const UP:=Vector3.UP
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
const IRON:=Color("373949")
const BRASS:=Color("bc8b4c")
const EDGE:=Color("e5bb74")
const SLATE:=Color("464558")
const OAK:=Color("815038")
const HEART:=Color("a66c44")
const PITCH:=Color("352629")
const STONE:=Color("434256")
const FIRE:=Color("ffb949")
var _panels:Array[MeshInstance3D]=[]
var _lights:Array[OmniLight3D]=[]
var _rng:=RandomNumberGenerator.new()

static func _level(z:float)->float:
	return Walk.level(z)

static func _pos(x:float,h:float,z:float)->Vector3:
	return Vector3(x,_level(z)+h,z)

# Connect vertical sections exactly, including rail caps. No angled boxes
# poking through neighboring treads at either change of grade.
static func _ribbon(m:Foundry,p:Vector3,q:Vector3,w:float,h:float,c:Color)->void:
	var x:=X*(w*.5)
	var y:=UP*h
	m.quad(p-x,p+x,q+x,q-x,c)
	m.quad(p-x-y,p-x,q-x,q-x-y,c.darkened(.32))
	m.quad(p+x,p+x-y,q+x-y,q+x,c.darkened(.21))

static func _head(z:float)->float:
	return lerpf(.136,.090,smoothstep(1.61,10.50,-z))

func _roadbed()->void:
	var m:=Foundry.new()
	var steps:=BAYS*7
	for i in steps:
		var a:=lerpf(TOP,TOE,float(i)/steps)
		var b:=lerpf(TOP,TOE,float(i+1)/steps)
		var z:=(a+b)*.5
		var base:=_level(z)
		_ribbon(m,_pos(0,-.08,a),_pos(0,-.08,b),3.63,.24,SLATE.darkened(.2))
		# Paired cut-stone stairs flank the cart track. A cross tie
		# bridges each riser at the feet of a person walking on the ties.
		var c:=OAK.lerp(PITCH,_rng.randf_range(.06,.51))
		m.beam(Vector3(0,base-.091,z),Vector3(1.074,.222,a-b-.012),c)
		m.beam(Vector3(0,base+.021,b+.031),Vector3(.477,.007,.011),c.lightened(.25))
		for side:float in [-1.,1.]:
			var tint:=SLATE.lightened(_rng.randf_range(.005,.15))
			m.beam(Vector3(.994*side,base-.109,z),Vector3(.92,.23,a-b-.008),tint)
			m.beam(Vector3(.397*side,base+.028,z),Vector3(.058,.018,.057),BRASS)
			if i%7==3:
				m.beam(Vector3(.955*side,base+.012,b+.052),Vector3(.73,.012,.036),BRASS)
			# Start at the exact end of the rail coming in from the road.
			var splice:=-1.610 if i==0 else a
			var p:=_pos(side*RAIL,_head(splice),splice)
			if i==0:p.y=.136
			var q:=_pos(side*RAIL,_head(b),b)
			_ribbon(m,p,q,.076,.026,EDGE.lerp(Color("d6d3c5"),.43))
			_ribbon(m,p-.026*UP,q-.026*UP,.05,.108,IRON)
			_ribbon(m,p-.026*UP,q-.026*UP,.074,.026,BRASS)
			if i%3==2:
				var pebble:=_pos(_rng.randf_range(1.17,1.33)*side,.005,z)
				m.ell(pebble,Vector3(.091,.044,.075),tint.darkened(.19),Vector3(0,z,.1),5)
	# The final flat section rests on the first chamber's existing stone.
	# Leave the slab uninterrupted under the rolling stock.
	for side:float in [-1.,1.]:
		var a:=_pos(side*RAIL,.090,TOE)
		var b:=_pos(side*RAIL,.090,LANDING)
		_ribbon(m,a,b,.076,.026,EDGE.lerp(Color("d6d3c5"),.43))
		_ribbon(m,a-.026*UP,b-.026*UP,.05,.057,IRON)
	for j in 2:
		var z:=lerpf(TOE,LANDING,.25+.5*j)
		m.beam(_pos(0,.024,z),Vector3(1.024,.051,.157),OAK)
		for side:float in [-1.,1.]:
			m.beam(_pos(.417*side,.055,z),Vector3(.053,.018,.054),BRASS)
	m.put(self,"Grade")

func _stratum(side:float,j:int,k:int)->Vector3:
	# Lateral rock ridges are deterministic at the joint between bays.
	var wave:=sin(1.47*j+1.75*k+side)
	var ripple:=sin(3.36*j-2.51*k)
	var z:=TOP-RUN*float(j)/4.
	var h:=float(k)*.59-.17
	if k>0 and k<6:h+=.096*wave
	return _pos(side*(1.60+.108*wave+.064*ripple),h,z)

func _wall(m:Foundry,side:float,bay:int)->void:
	# Extend the last rock seam into the retaining wall that
	# surrounds the landing. Keep the centerline and its rails clear.
	if bay==BAYS-1:
		for col in range(5):
			var x:float=1.58+col*.83
			var z:float=TOP-(bay+1)*RUN
			var ridge:=_pos(x*side,0.,z)
			var band:=STONE.lerp(Color("675453"),.27)
			for k in 5:
				var offset:=Vector3(side*.09*sin(col+2.4*k),.81*k-.11,.5+.13*cos(2*col+k))
				var base:=ridge+offset
				var pitch:=Vector3(.025*k,.11*sin(k+col),.04*cos(k))
				m.ell(base,Vector3(.53,.74,.63),band.darkened(.075*((k+2*col)%4)),pitch,6)

	for j in range(bay*4,bay*4+4):
		for k in 6:
			var a:=_stratum(side,j,k)
			var b:=_stratum(side,j+1,k)
			var c:=_stratum(side,j+1,k+1)
			var d:=_stratum(side,j,k+1)
			var tint:=STONE.lerp(Color("776063"),.12+.25*absf(cos(j*1.3+k+side)))
			tint=tint.lightened(_rng.randf_range(-.087,.08))
			if k==0:tint=tint.darkened(.32)
			if side<0.:
				m.tri(a,b,d,tint)
				m.tri(b,c,d,tint.darkened(.13))
			else:
				m.tri(a,d,b,tint)
				m.tri(b,d,c,tint.darkened(.13))
			if k==2 and j%3==2:
				# Thin, broken copper vein follows the actual rock face.
				m.tube([a.lerp(d,.84),d.lerp(b,.54),b.lerp(c,.19)],[.009,.025,.008],BRASS,4)
	var a:=TOP-bay*RUN
	var b:=a-RUN
	# Long curb and conduit, anchored clear of the passage.
	for j in 4:
		var za:=lerpf(a,b,j*.25)
		var zb:=lerpf(a,b,(j+1)*.25)
		_ribbon(m,_pos(1.34*side,.17,za),_pos(1.34*side,.17,zb),.17,.27,PITCH)
	for y:float in [.91,1.05]:
		m.tube([_pos(1.339*side,y,a),_pos(1.339*side,y-.042,(a+b)*.5),_pos(1.339*side,y,b)],[.024],IRON if y<1. else BRASS)
	if (bay+int(side>0))%2==1:
		var root:=_pos(1.355*side,.23,a-.98)
		for j in 4:
			var p:=root+Z*(j-1.5)*.096-X*side*.077
			var height:=.115+_rng.randf_range(.021,.26)
			var face:=Color("69bcc0").lerp(Color("2a586a"),_rng.randf())
			m.loft([[p.y,.074,.058,p.x,p.z],[p.y+height,.05,.067,p.x-.053*side,p.z],[p.y+height+.12,.003,.003,p.x-.1*side,p.z+.03]],face,5)

func _brace(m:Foundry,side:float,z:float)->void:
	var f:=_pos(1.365*side,0,z)
	m.beam(f+UP*1.53,Vector3(.215,3.16,.204),OAK,Vector3(0,0,side*.023))
	for j in 3:
		m.beam(f+UP*1.59+Z*((j-1)*.049)-X*side*.108,Vector3(.009,2.52,.011),HEART if j==1 else PITCH,Vector3(0,0,side*.023))
	for h:float in [.24,1.,2.49,2.83]:
		var p:=f+UP*h-X*side*.023*(h-1.53)
		m.beam(p,Vector3(.236,.103,.232),IRON)
		m.beam(p-X*.125*side,Vector3(.022,.055,.056),BRASS,Vector3(PI*.25,0,0))
	m.beam(f-X*side*.29+UP*2.674,Vector3(.141,.769,.184),HEART,Vector3(0,0,side*.72))
	m.beam(f-X*side*.116+UP*2.47+Z*.112,Vector3(.12,.202,.028),IRON,Vector3(0,0,side*.72))
	m.beam(f-X*side*.116+UP*2.47+Z*.135,Vector3(.043,.043,.022),EDGE)

func _lamp(m:Foundry,glow:Foundry,side:float,z:float)->void:
	var base:=_pos(1.105*side,1.74,z)
	m.beam(base+UP*.365+X*.114*side,Vector3(.343,.048,.092),IRON)
	m.rim(base+.278*UP,.081,.014,BRASS,false,8)
	for h:float in [-.16,.13]:
		m.disc(base.x,base.y+h,base.z,.124,.048,IRON,8)
		m.disc(base.x,base.y+h+.019,base.z,.127,.013,EDGE,8)
	for k in 4:
		var post:=base+X*.086*cos(k*PI*.5)+Z*.086*sin(k*PI*.5)
		m.beam(post,Vector3(.022,.278,.022),BRASS)
	m.loft([[base.y+.17,.116,.116,base.x,base.z],[base.y+.215,.052,.052,base.x,base.z]],BRASS,8)
	glow.disc(base.x,base.y-.113,base.z,.082,.245,Color("ffedaa"),8)
	var lamp:=OmniLight3D.new()
	lamp.name="Wick%d"%_lights.size()
	lamp.position=base-X*side*.146
	lamp.light_color=FIRE
	lamp.light_energy=1.23
	lamp.omni_range=3.25
	lamp.omni_attenuation=1.26
	lamp.shadow_enabled=false
	_lights.append(lamp)
	add_child(lamp)

func _roof(m:Foundry,bay:int,posts:Array[float])->void:
	var z:=TOP-RUN*bay
	for post in posts:
		m.beam(_pos(0,3.01,post),Vector3(3.074,.226,.23),OAK)
		m.beam(_pos(0,2.922,post+.114),Vector3(2.53,.019,.023),HEART)
		for side:float in [-1.,1.]:
			m.beam(_pos(.845*side,3.01,post),Vector3(.154,.247,.245),IRON)
			m.beam(_pos(.845*side,3.01,post+.133),Vector3(.071,.07,.021),BRASS,Vector3(0,0,.785))
	for j in 4:
		var a:=z-RUN*j*.25
		var b:=z-RUN*(j+1)*.25
		for side:float in [-1.,1.]:
			var color:=SLATE.darkened(.30+.113*(j%2))
			var peak:=_pos(0,3.44,a)
			var eave:=_pos(1.79*side,3.18,a)
			var ridge:=_pos(0,3.44,b)
			var end:=_pos(1.79*side,3.18,b)
			if side<0.:m.quad(peak,eave,end,ridge,color)
			else:m.quad(peak,ridge,end,eave,color)
			_ribbon(m,_pos(1.06*side,3.255,a),_pos(1.06*side,3.255,b),.136,.157,HEART)

func build()->void:
	if not _panels.is_empty():return
	_rng.seed=1738
	_roadbed()
	for i in BAYS:
		var posts:Array[float]=[TOP-.167-i*RUN]
		if i==BAYS-1:posts.append(TOE+.14)
		var roof:=Foundry.new()
		_roof(roof,i,posts)
		_panels.append(roof.put(self,"Cap%d"%i))
		for side:float in [-1.,1.]:
			var m:=Foundry.new()
			_wall(m,side,i)
			for z in posts:_brace(m,side,z)
			var panel:=m.put(self,("West" if side<0. else "East")+str(i))
			if i%2==0 and side==(-1. if i==2 else 1.):
				var glow:=Foundry.new()
				_lamp(m,glow,side,posts[0])
				m.put(panel,"Sconce")
				glow.put(panel,"Glass",Vector3.ZERO,true)
			_panels.append(panel)

# Probe the segment between the lens and the middle of the body. A low
# camera in the passage sees all the timbering. Only the piece between
# an outside camera and the pilgrim opens when freely orbiting the view.
func update_view(eye:Vector3,feet:Vector3,elapsed:float,reduced:bool)->void:
	if _panels.is_empty():return
	var start:=feet+UP*1.24
	var dz:=eye.z-start.z
	for i in BAYS:
		var top:=TOP-i*RUN+.22
		var toe:=top-RUN-.44
		var a:=0.
		var b:=1.
		var enters:=true
		if absf(dz)<.0001:enters=eye.z>=toe and eye.z<=top
		else:
			var t:=(top-start.z)/dz
			var q:=(toe-start.z)/dz
			a=maxf(0.,minf(t,q))
			b=minf(1.,maxf(t,q))
			enters=a<=b
		var roof:=true
		var left:=true
		var right:=true
		if enters:
			for n in 3:
				var point:=start.lerp(eye,lerpf(a,b,n*.5))
				if point.y-_level(point.z)>2.47:roof=false
				if point.x<-.785:left=false
				if point.x>.785:right=false
		_panels[i*3].visible=roof
		_panels[i*3+1].visible=left
		_panels[i*3+2].visible=right
	for i in _lights.size():
		var lamp:=_lights[i]
		lamp.visible=absf(feet.z-lamp.position.z)<5.5
		if lamp.visible:lamp.light_energy=1.23 if reduced else 1.23+.07*sin(6.9*elapsed+2.31*i)+.039*sin(11.4*elapsed+i)
