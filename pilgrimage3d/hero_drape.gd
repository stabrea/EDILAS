extends RefCounted
## The garment hangs from shoulder sockets. Each fighter has their own
## momentum and wave clock, advanced only when the animation clock advances.
const MeshBuilder = preload("res://pilgrimage3d/hero_mesh.gd")
const CLOTH := preload("res://pilgrimage3d/travel_cloth.gdshader")
const SPRING := 17.0
var _mantle: MeshInstance3D
var _ribbon: MeshInstance3D
var _wool: ShaderMaterial
var _silk: ShaderMaterial
var _previous := -1.0
var _phase := 0.0
var _pull := Vector3.ZERO
var _velocity := Vector3.ZERO
var _uniform := Vector4.INF

static func _weave(part: MeshInstance3D, silk: bool) -> ShaderMaterial:
	var weave := ShaderMaterial.new()
	weave.shader = CLOTH
	weave.set_shader_parameter(&"silk",silk)
	part.material_override = weave
	# Include motion beyond the static hem in the shadow and camera cull.
	part.extra_cull_margin = 0.32
	return weave

func bind_garments(mantle: MeshInstance3D, ribbon: MeshInstance3D) -> void:
	_mantle = mantle
	_ribbon = ribbon
	_wool = _weave(mantle,false)
	_silk = _weave(ribbon,true)
	_previous = -1.0
	_uniform = Vector4.INF

func pose(time: float, speed: float, action: String, t: float, spine: Vector3, still: bool) -> void:
	var swing := action=="attack" or action=="chop"
	var wind := smoothstep(0.0,0.34,t)-smoothstep(0.34,0.54,t) if swing else 0.0
	var cut := smoothstep(0.33,0.58,t)-smoothstep(0.67,1.0,t) if swing else 0.0
	var gust := sin(t*PI) if action in ["hit","jump","dodge"] else 0.0
	var push := clampf(speed+0.55*cut+0.76*gust,0.0,1.0)
	var twist := clampf(-spine.y*0.4+0.47*wind-0.65*cut,-1.0,1.0)
	var target := Vector3(push,twist,maxf(cut,gust))
	var dt := time-_previous
	if still or _previous<0.0 or dt<0.0 or dt>0.32:
		_velocity = Vector3.ZERO
		_pull = Vector3(push,0.0,0.0) if still else target
		_phase = 0.0
	elif dt>0.0:
		# Exact critically damped spring step. After a swing the hem keeps
		# travelling briefly, even when the actor has returned to guard.
		var e := exp(-SPRING*dt)
		var offset := _pull-target
		var drift := (_velocity+SPRING*offset)*dt
		_pull = target+(offset+drift)*e
		_velocity = (_velocity-SPRING*drift)*e
		_phase = fposmod(_phase+dt*(3.0+6.2*_pull.x+3.6*_pull.z),TAU)
	_previous = time
	var pulse := 0.0 if still else sin(_phase)
	var lift := _pull.x
	var drag := _pull.y
	var whip := _pull.z
	_mantle.rotation = Vector3(0.13+0.57*lift+0.16*whip-0.48*minf(0.0,spine.x)+0.021*pulse,
		0.39*drag,0.14*drag+0.022*pulse)
	_ribbon.rotation = Vector3(0.12+0.31*lift+0.10*pulse,0.12+0.97*lift+0.28*drag,
		-0.045+0.11*lift+0.16*whip-0.14*drag+0.04*pulse)
	var wave := Vector4(_phase,drag,lift,0.0 if still else 0.26+0.43*lift+0.31*whip)
	if _uniform!=wave:
		_wool.set_shader_parameter(&"motion",wave)
		_silk.set_shader_parameter(&"motion",wave)
		_uniform = wave

static func _cloth(u: float, t: float) -> Vector3:
	var fold := 0.023*cos(u*PI*4.0+0.52*t)+0.008*cos(u*PI*7.0-0.9*t)
	var fall := t*1.12
	var width := 0.166+0.215*pow(t,0.69)
	var tip := pow(t,4.0)*(0.033*sin(13.0*u+1.15)+0.086*u*u+0.015*sin(7*u))
	return Vector3(u*width+0.032*t*t, -fall+tip-0.019*absf(u),
		-0.039-0.207*pow(t,0.68)+fold*(0.38+t*0.58)+u*u*(0.057+0.061*t))

static func cape(g: MeshBuilder, look: Dictionary, detailed: bool) -> void:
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
				var color := g.cloth.darkened(0.12*maxf(cos(4*PI*u),0.0)+0.12*absf(u))
				if t in [0.055,0.926,0.959,0.941]:
					color = g.gold.darkened(0.12)
				elif t==1.0:
					color = g.cloth.darkened(0.38)
				elif t<0.1:
					color = g.cloth.lightened(0.07)
				g.quad(last[i],last[i+1],row[i+1],row[i],color)
		last = row
	for side: float in [-1.0,1.0]:
		var seam: Array = []
		for t: float in hem:
			seam.append(_cloth(side,t))
		g.tube(seam,[0.006],g.gold.darkened(0.16),4)
		if detailed:
			var edging: Array = []
			for t: float in hem:
				edging.append(_cloth(side*0.943,t)+Vector3.FORWARD*0.002)
			g.tube(edging,[0.0025],g.gold.darkened(0.21),4)
	var accent: Color = Color("6de6db") if look.get("pin",0)==2 else Color("fff2bb")
	_crest(g,accent,detailed)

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
		var n := 21 if detailed else 10
		var length := 0.82 if layer==0 else 0.55
		var last_top := Vector3.ZERO
		var last_mid := Vector3.ZERO
		var last_base := Vector3.ZERO
		var lining: Array = []
		for i in n+1:
			var t := float(i)/n
			var wave := t*TAU*1.16+layer*0.91
			var center := Vector3(t*length,
				-0.03-0.131*t+0.029*sin(wave)-0.126*t*layer,
				-0.038-0.24*t+0.018*sin(wave+1.3)-0.046*layer)
			var width := (0.063 if layer==0 else 0.042)*(1.0-0.32*t)
			var axis := Vector3(-0.29*cos(wave),1.0,0.56*sin(wave-0.5)).normalized()
			var top := center+axis*width
			var base := center-axis*width
			var mid := center+Vector3.FORWARD*0.009
			if i==n:
				mid.x -= 0.051
				base.x += 0.016
			lining.append(top)
			if i>0:
				g.quad(last_top,top,mid,last_mid,g.scarf.lightened(0.086) if layer==0 else g.scarf)
				g.quad(last_mid,mid,base,last_base,g.scarf.darkened(0.15+layer*0.12))
			last_top = top
			last_mid = mid
			last_base = base
		if detailed:
			g.tube(lining,[0.002],g.scarf.lightened(0.3),4)
