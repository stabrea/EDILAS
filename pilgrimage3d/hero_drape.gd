extends RefCounted
## The garment hangs from shoulder sockets. Each fighter has their own
## momentum and wave clock, advanced only when the animation clock advances.
const MeshBuilder = preload("res://pilgrimage3d/hero_mesh.gd")
const CLOTH := preload("res://pilgrimage3d/travel_cloth.gdshader")
const SPRING := 17.0
const LINKS := 8
const TAIL_LENGTH := [0.82,0.55]
var _indoor := false
var _wet := 0.0
var _frame := Transform3D.IDENTITY
var _knots := PackedVector3Array()
var _direction := PackedVector3Array()
var _rate := PackedVector3Array()
var _mantle: MeshInstance3D
var _ribbon: MeshInstance3D
var _wool: ShaderMaterial
var _silk: ShaderMaterial
var _previous := -1.0
var _phase := 0.0
var _pull := Vector3.ZERO
var _velocity := Vector3.ZERO
var _hem := Vector2.ZERO
var _uniform := Vector4.INF

static func _weave(part: MeshInstance3D, silk: bool) -> ShaderMaterial:
	var weave := ShaderMaterial.new()
	weave.shader = CLOTH
	weave.set_shader_parameter(&"silk",silk)
	part.material_override = weave
	# Include motion beyond the static hem in the shadow and camera cull.
	part.extra_cull_margin = 0.98 if silk else 0.32
	return weave

func bind_garments(mantle: MeshInstance3D, ribbon: MeshInstance3D) -> void:
	_mantle = mantle
	_ribbon = ribbon
	_wool = _weave(mantle,false)
	_silk = _weave(ribbon,true)
	_previous = -1.0
	_uniform = Vector4.INF
	_knots.resize(2*(LINKS+1))
	_direction.resize(2*LINKS)
	_rate.resize(2*LINKS)

func set_climate(indoors: bool, rain: float) -> void:
	_indoor = indoors
	_wet = clampf(rain,0.0,1.0)

func pose(time: float, speed: float, action: String, t: float, spine: Vector3, still: bool, frame: Transform3D = Transform3D.IDENTITY) -> void:
	var dt := time-_previous
	var step := frame.origin-_frame.origin
	step.y = 0.0
	var reset := still or _previous<0.0 or dt<0.0 or dt>0.32 or step.length()>maxf(0.25,dt*11.0)
	var turn := 0.0
	var pace := speed
	if not reset and dt>0.0:
		# A change of facing and a sideways step pull opposite edges of the hem.
		# Use the shortest arc through the +/- pi seam and discard room changes.
		var yaw := frame.basis.get_euler().y
		var yaw_rate := angle_difference(_frame.basis.get_euler().y,yaw)/dt
		var travel := step.rotated(Vector3.UP,-yaw)/(4.10*dt)
		if not step.is_zero_approx():
			pace = minf(1.0,travel.length())*(0.66+0.34*maxf(0.0,travel.normalized().z))
		turn = clampf(-yaw_rate*0.145+travel.x*0.65,-1.0,1.0)
	_frame = frame
	var swing := action=="attack" or action=="chop"
	var wind := smoothstep(0.0,0.34,t)-smoothstep(0.34,0.54,t) if swing else 0.0
	var cut := smoothstep(0.33,0.58,t)-smoothstep(0.67,1.0,t) if swing else 0.0
	var gust := sin(t*PI) if action in ["hit","jump","dodge"] else 0.0
	var push := clampf(pace+0.55*cut+0.76*gust,0.0,1.0)*(1.0-0.36*_wet)
	var twist := clampf(-spine.y*0.4+0.47*wind-0.65*cut+0.83*turn,-1.0,1.0)
	var target := Vector3(push,twist,maxf(cut,gust))
	if reset:
		_velocity = Vector3.ZERO
		_pull = Vector3(push,0.0,0.0) if still else target
		_phase = 0.0
	elif dt>0.0:
		# Exact critically damped spring step. After a swing the hem keeps
		# travelling briefly, even when the actor has returned to guard.
		var response := SPRING*(1.0-0.25*_wet)
		var e := exp(-response*dt)
		var offset := _pull-target
		var drift := (_velocity+response*offset)*dt
		_pull = target+(offset+drift)*e
		_velocity = (_velocity-response*drift)*e
		_phase = fposmod(_phase+dt*(3.0+6.2*_pull.x+3.6*_pull.z),TAU)
	_previous = time
	var lift := _pull.x
	var drag := _pull.y
	var whip := _pull.z
	var breeze := 0.0 if _indoor else 0.21
	var strength := (breeze+0.47*lift+0.26*whip+0.15*absf(drag))*(1.0-0.46*_wet)
	var wave := Vector4(_phase,drag,lift,0.0 if still else strength)
	var pulse := sin(_phase)*wave.w
	_mantle.rotation = Vector3(0.088+0.48*lift+0.13*whip-0.48*minf(0.0,spine.x)+0.036*pulse,
		0.22*drag,-0.054*drag+0.033*pulse)
	_ribbon.rotation = Vector3(0,1.08+0.12*drag,0)
	if reset or dt>0.0:
		# The bottom of the heavy mantle is still unfolding when the
		# shoulders stop. Transfer the additional bend only to the hem.
		var shoulder := Vector2(lift,drag)
		_hem = shoulder if reset else _hem.lerp(shoulder,1.0-exp(-(8.5-2.2*_wet)*dt))
		_wool.set_shader_parameter(&"hem_lag",_hem-shoulder)
		_bend(dt,reset,wave)
	if _uniform!=wave:
		_wool.set_shader_parameter(&"motion",wave)
		_silk.set_shader_parameter(&"motion",wave)
		_uniform = wave

# Eight constant-length links per tail. Each link responds to gravity and
# drag with its own damped spring. The loose ends take longer to reverse
# than the folds at the knot. Normalization keeps the silk from stretching.
func _bend(dt: float, reset: bool, wave: Vector4) -> void:
	var inverse := _ribbon.basis.transposed()
	var down := -_mantle.basis.y.normalized()
	var inward := _mantle.basis.z.normalized()
	var socket := _ribbon.position-_mantle.position
	for layer in 2:
		var length: float = TAIL_LENGTH[layer]/LINKS
		var start := layer*(LINKS+1)
		var point := Vector3(0.0,-0.014,-0.021-0.013*layer)
		_knots[start] = inverse*point
		for j in LINKS:
			var k := layer*LINKS+j
			var u := (j+0.5)/LINKS
			var shoulder := exp(-5.3*u)
			var angle := wave.x-7.4*u+1.85*layer
			var flutter := wave.w*u
			var side := (0.88+0.41*layer)*shoulder+0.07+0.19*layer-0.15*u
			side += 0.115*sin(u*TAU+layer)+0.52*flutter*sin(angle)-0.66*u*wave.y
			var rear := 0.17+1.12*shoulder+0.09*cos(u*TAU)
			rear += wave.z*(2.7-0.63*u)+0.4*flutter*cos(angle)
			var gravity := 1.0+_wet*0.56+0.18*layer-0.36*shoulder
			gravity -= 0.49*flutter*sin(angle-0.73)
			var target := Vector3(side,-gravity,-rear).normalized()
			if reset:
				_direction[k] = target
				_rate[k] = Vector3.ZERO
			else:
				var response := (31.0-21.5*u+3.5*layer)*(1.0-0.24*_wet)
				var decay := exp(-response*dt)
				var offset := _direction[k]-target
				var drift := (_rate[k]+response*offset)*dt
				_direction[k] = target+(offset+drift)*decay
				_rate[k] = (_rate[k]-response*drift)*decay
			# Keep the tips outside the wool even when saturated or braking.
			# Project against its curved back, then spend the remainder of
			# this link's length along the cloth instead of stretching it.
			var link := _direction[k].normalized()*length
			var origin := point+socket
			var depth := maxf(0.0,(origin+link).dot(down)/1.12)
			var limit := -0.067-0.207*pow(depth,0.68)-origin.dot(inward)
			if link.dot(inward)>limit:
				limit = maxf(-length,limit)
				link = inward*limit+link.slide(inward).normalized()*sqrt(maxf(0.0,length*length-limit*limit))
			point += link
			_knots[start+j+1] = inverse*point
	_silk.set_shader_parameter(&"knots",_knots)

static func _cloth(u: float, t: float) -> Vector3:
	var fold := 0.023*cos(u*PI*4.0+0.52*t)+0.008*cos(u*PI*7.0-0.9*t)
	var fall := t*1.12
	var width := 0.166+0.215*pow(t,0.69)
	var tip := pow(t,4.0)*(0.033*sin(13.0*u+1.15)+0.086*u*u+0.015*sin(7*u))
	return Vector3(u*width+0.032*t*t, -fall+tip-0.019*absf(u),
		-0.039-0.207*pow(t,0.68)+fold*(0.38+t*0.58)+u*u*(0.057+0.061*t))

static func cape(g: MeshBuilder, look: Dictionary, detailed: bool, armor: String="") -> void:
	var cloth := g.cloth
	var trim := g.gold
	if not g.sleepwear:
		match armor:
			"hide_coat":
				cloth = cloth.lerp(Color("6e3824"),0.68)
				trim = Color("dfa566")
			"chain_mail":
				cloth = cloth.lerp(Color("213956"),0.55)
				trim = Color("c2d2de")
			"veil_cloak":
				cloth = cloth.lerp(Color("54337d"),0.72)
				trim = Color("80f6e5")
	var count := 32 if detailed else 16
	var hem := [0.0,0.045,0.055,0.16,0.27,0.43,0.54,0.65,0.80,0.916,0.926,0.953,0.959,0.985,1.0] if detailed else [0.0,0.12,0.29,0.44,0.59,0.76,0.92,0.941,1.0]
	var last: Array[Vector3] = []
	for t: float in hem:
		var row: Array[Vector3] = []
		for i in count+1:
			var u := 2.0*i/count-1.0
			row.append(_cloth(u,t))
		if not last.is_empty():
			for i in count:
				var u := (2.0*i+1.0)/count-1.0
				var color := cloth.darkened(0.12*maxf(cos(4*PI*u),0.0)+0.12*absf(u))
				if t in [0.055,0.926,0.959,0.941]:
					color = trim.darkened(0.12)
				elif t==1.0:
					color = cloth.darkened(0.38)
				elif t<0.1:
					color = cloth.lightened(0.07)
				g.quad(last[i],last[i+1],row[i+1],row[i],color)
		last = row
	for side: float in [-1.0,1.0]:
		var seam: Array = []
		for t: float in hem:
			seam.append(_cloth(side,t))
		g.tube(seam,[0.006],trim.darkened(0.16),4)
		if detailed:
			var edging: Array = []
			for t: float in hem:
				edging.append(_cloth(side*0.943,t)+Vector3.FORWARD*0.002)
			g.tube(edging,[0.0025],trim.darkened(0.21),4)
	var accent: Color = Color("6de6db") if look.get("pin",0)==2 else Color("fff2bb")
	_crest(g,trim if not armor.is_empty() and not g.sleepwear else accent,detailed)

static func _at(x: float, y: float, offset: float = 0.0) -> Vector3:
	var t := 0.264+y/1.12
	var u := x/(0.166+0.215*pow(t,0.69))
	return _cloth(u,t)+Vector3.FORWARD*(0.007+offset)

static func _crest(g:MeshBuilder,accent:Color,detailed:bool) -> void:
	# Stitch the eclipse around the Mark, following the pleats underneath.
	var n := 32 if detailed else 16
	var rim: Array = []
	for i in n+1:
		var a := TAU*i/n
		rim.append(_at(0.077*cos(a),0.077*sin(a)))
		if i%2 == 0 and detailed:
			var dist := 0.102 if i%4==0 else 0.091
			g.tri(_at(0.081*cos(a-0.07),0.081*sin(a-0.07)),_at(dist*cos(a),dist*sin(a)),_at(0.081*cos(a+0.07),0.081*sin(a+0.07)),g.gold)
	g.tube(rim,[0.0045],g.gold,4)
	for i in 8:
		var a := TAU*i/8
		var b := TAU*(i+1)/8
		var x0 := cos(a)*(0.061 if i%2==0 else 0.017)
		var x1 := cos(b)*(0.061 if i%2==1 else 0.017)
		var y0 := sin(a)*(0.137 if i%2==0 else 0.046)
		var y1 := sin(b)*(0.137 if i%2==1 else 0.046)
		g.tri(_at(0.0,0.0,0.019),_at(x0,y0,0.008),_at(x1,y1,0.008),g.gold if i%2==0 else g.gold.darkened(0.29))
	g.quad(_at(0.0,-0.047,0.023),_at(0.014,0.0,0.023),_at(0.0,0.047,0.023),_at(-0.014,0.0,0.023),accent)

static func tails(g:MeshBuilder, detailed:bool) -> void:
	for layer in 2:
		# The shader maps the pattern's x (distance along the silk), y
		# (width) and z (separate layers) onto the curved centre lines.
		var n := LINKS*(3 if detailed else 2)
		var length: float = TAIL_LENGTH[layer]
		var last_top := Vector3.ZERO
		var last_mid := Vector3.ZERO
		var last_base := Vector3.ZERO
		var lining: Array = []
		for i in n+1:
			var t := float(i)/n
			var center := Vector3(t*length,0.0,-0.08*layer)
			var width := (0.057 if layer==0 else 0.041)*(1.0-0.31*t)
			var top := center+Vector3.UP*width
			var base := center-Vector3.UP*width
			var mid := center+Vector3.FORWARD*0.009
			if i==n:
				mid.x -= 0.028 if detailed else 0.034
			lining.append(top)
			if i>0:
				g.quad(last_top,top,mid,last_mid,g.scarf.lightened(0.086) if layer==0 else g.scarf)
				g.quad(last_mid,mid,base,last_base,g.scarf.darkened(0.15+layer*0.12))
			last_top = top
			last_mid = mid
			last_base = base
		if detailed:
			g.tube(lining,[0.002],g.scarf.lightened(0.3),4)
