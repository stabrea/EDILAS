extends Node3D
## A single depth-tested batch beneath the combat warnings. Events keep their
## original world position while the actors and camera move away.
const Patterns = preload("res://arena/patterns.gd")
const UNIT := 22.0
const BASE := 0.035
const LIMIT := 4
const WARM := Color("#ffad4b")
const SOOT := Color("#241e25")
const SUN := Vector3(-0.57,0.72,0.38)

class Strike:
	var origin: Vector3
	var born: float
	var duration: float
	var scale: float
	var heat: Color
	var ground: Color
	var paths: Array[PackedVector3Array] = []
	var scatter := PackedVector3Array()
	var dust := PackedVector3Array()

var _events: Array[Strike] = []
var _surface := MeshInstance3D.new()
var _mesh := ImmediateMesh.new()
var _time := -1.0
var _last_state := ""
var _last_action := ""
var _last_move := ""
var _last_life := 0.0
var _last_count := 0
var _last_dash := 0.0
var _grounded := true
var _id := ""
var _circle := PackedVector2Array()
var _phase := -1
var _erased := 0

func _init() -> void:
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo = true
	ink.vertex_color_is_srgb = true
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	ink.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ink.render_priority = 2
	_surface.name = "FloorDebris"
	_surface.mesh = _mesh
	_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_surface.material_override = ink
	_surface.hide()
	add_child(_surface)
	for i in 11:
		_circle.append(Vector2.from_angle(i * TAU / 10.0))

func _clear() -> void:
	_events.clear()
	_surface.hide()
	_mesh.clear_surfaces()

func update_impact(a: Dictionary, player: Vector3, foe: Vector3, reduced: bool) -> void:
	var now: float = a.time
	# Reusing a viewport, scrubbing a replay or switching effects back on
	# must never recreate a contact that happened outside this frame.
	if reduced or _id != a.id or _time < 0.0 or now < _time or now - _time > 0.25:
		_clear()
	elif now == _time:
		return
	else:
		for i in range(_events.size()-1,-1,-1):
			var e := _events[i]
			if now-e.born >= e.duration or (e.origin.y>0.1 and (_phase!=a.phase or _erased!=a.erased)):
				_events.remove_at(i)
		_detect(a,player,foe)
		if not _events.is_empty():
			_draw_events(now)
		elif _surface.visible:
			_clear()
	_time = now
	_last_state = a.state
	_last_action = a.action
	_last_move = a.move
	_last_life = a.life
	_last_count = a.attack_count
	_last_dash = a.dash
	_grounded = a.grounded
	_phase = a.phase
	_erased = a.erased
	_id = a.id

func _detect(a: Dictionary, player: Vector3, foe: Vector3) -> void:
	if _last_state=="shift" and a.state=="ready": return
	# Burn ticks, reflected hits, misses and fully absorbed blows cannot
	# fracture the paving. The simulation clears the action on a knockout.
	var heavy: bool = a.action=="heavy" or (a.state=="death" and _last_action=="heavy")
	if heavy and a.attack_count>_last_count and a.life<_last_life and foe.y<0.01:
		_spawn(a,foe,1.02,WARM)
	if a.grounded and (not _grounded or (a.dash>0.0 and _last_dash<=0.0)):
		var feet := player
		if feet.y > 0.01:
			# The visual lane can move past a pad edge on a crossover.
			feet.z = clampf(feet.z,-1.16,0.75)
		_spawn(a,feet,0.45,WARM,true,float(a.dash_dir) if a.dash>0.0 else 0.0)
	if a.state!="strike" or _last_state!="tell" or _last_move!=a.move: return
	var tint := Color(Patterns.FOES[a.id][5])
	match a.move:
		"bounce","anvil","breach","burrow","flurry","quake":
			_spawn(a,foe,1.42,tint)
		"pound","boulder","maul","split":
			for zone: Rect2 in a.zones:
				var x := zone.get_center().x/UNIT
				if x>=0.0 and x<=Patterns.WIDTH/UNIT:
					_spawn(a,Vector3(x,0,0),0.83 if a.move=="split" else 1.37,tint)

func _spawn(a: Dictionary, p: Vector3, scale_factor: float, tint: Color, soft:=false, dash:=0.0) -> void:
	if _events.size()==LIMIT: _events.pop_front()
	var e := Strike.new()
	e.born = a.time
	e.origin = p+Vector3.UP*BASE
	e.duration = 0.39 if soft else 1.63
	e.scale = scale_factor
	e.heat = tint
	e.ground = Color("#af8157") if a.id=="wyrm" else Color("#997059") if a.id=="kraken" else Color("#807b7d")
	_events.append(e)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([a.id,a.phase,a.seq,a.attack_count,roundi(p.x*UNIT),soft])
	if not soft:
		for i in 7:
			var angle := (float(i)+rng.randf_range(-0.26,0.26))*TAU/7
			var axis := Vector3(cos(angle),0,sin(angle)*0.89)*scale_factor*rng.randf_range(0.69,1.26)
			var side := axis.cross(Vector3.UP)
			var crack := PackedVector3Array([e.origin])
			for j in range(1,5):
				crack.append(e.origin+axis*(j*0.25)+side*rng.randf_range(-0.12,0.12))
			e.paths.append(crack)
			if i%2==0:
				e.paths.append(PackedVector3Array([crack[2],crack[2]+axis*0.11+side*0.21,crack[2]+axis*0.36+side*0.27]))
		for i in 10:
			var angle := (float(i)+rng.randf())*TAU*0.1
			e.scatter.append(Vector3(cos(angle)*rng.randf_range(1.4,3.1),rng.randf_range(1.5,4.9),sin(angle)*1.94))
	for i in (5 if soft else 8):
		var angle := (float(i)+rng.randf())*TAU/(5.0 if soft else 8.0)
		e.dust.append(Vector3(cos(angle)-dash*1.35,rng.randf_range(0.22,0.55),sin(angle)*0.84))

func _draw_events(now: float) -> void:
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for e in _events:
		var age := now-e.born
		var t := age/e.duration
		if not e.paths.is_empty():
			_fissures(e,age,t)
			if age<1.07: _gravel(e,age)
		var mist := age/minf(0.62,e.duration)
		if mist<1.0: _puffs(e,mist)
	_mesh.surface_end()
	_surface.show()

func _tri(a: Vector3,b: Vector3,c: Vector3,ink: Color) -> void:
	_mesh.surface_set_color(ink)
	_mesh.surface_add_vertex(a)
	_mesh.surface_add_vertex(b)
	_mesh.surface_add_vertex(c)

func _blur(p: Vector3,x: Vector3,y: Vector3,ink: Color) -> void:
	var prev := p+x
	var clear := Color(ink,0)
	for i in range(1,11):
		var next := p+x*_circle[i].x+y*_circle[i].y
		_mesh.surface_set_color(ink)
		_mesh.surface_add_vertex(p)
		_mesh.surface_set_color(clear)
		_mesh.surface_add_vertex(prev)
		_mesh.surface_add_vertex(next)
		prev = next

func _fissures(e: Strike,age: float,t: float) -> void:
	var strength := 1.0-smoothstep(0.58,1.0,t)
	var glow := 1.0-smoothstep(0.035,0.47,age)
	var span := e.scale*(0.45+0.55*smoothstep(0,0.11,age))
	_blur(e.origin,Vector3.RIGHT*span,Vector3.BACK*span*0.82,Color(SOOT,0.73*strength))
	if glow>0:
		_blur(e.origin,Vector3.RIGHT*span*1.26,Vector3.BACK*span,Color(e.heat,0.52*glow))
	for path in e.paths:
		var spur := path.size()<5
		for j in range(1,path.size()):
			var u := float(j-1)/(path.size()-1)
			var progress := clampf((age*9.0+0.28-u-(0.33 if spur else 0.0))*(path.size()-1),0.0,1.0)
			if progress<=0: break
			var a := path[j-1]
			var b := a.lerp(path[j],progress)
			var edge := (b-a).cross(Vector3.UP).normalized()*e.scale*(0.014 if spur else 0.032)*(1.0-u*0.83)
			var end := edge*(0.04 if j==path.size()-1 else 0.72)
			var ink := Color(SOOT,0.97*strength)
			_tri(a-edge,b-end,b+end,ink)
			_tri(a-edge,b+end,a+edge,ink)
			_tri(a+edge,b+end,a+edge*1.52,Color(e.ground.lightened(0.58),0.7*strength))
			if glow>0 and not spur:
				var ember := e.heat.lerp(Color("#ffedc9"),u*0.8)
				_tri(a-edge*0.45,b,a+edge*0.55,Color(ember,glow))
				if j==path.size()-1:
					_blur(b,Vector3.RIGHT*0.13,Vector3.BACK*0.10,Color(ember,glow*0.94))

func _gravel(e: Strike,age: float) -> void:
	var fade := 1.0-smoothstep(0.71,1.07,age)
	for i in e.scatter.size():
		# A short ballistic flight, one damped bounce, then rest on the slab.
		var speed := e.scatter[i]
		var flight := speed.y/8.6
		var first := minf(age,flight)
		var bounce := clampf(age-flight,0.0,flight*0.31)
		var foot := e.origin+Vector3(speed.x,0,speed.z)*e.scale*(0.052+first+0.34*bounce)
		var lift := first*(speed.y-8.6*first)+bounce*(speed.y*0.31-8.6*bounce)
		var r := (0.033+0.016*(i%4))*e.scale
		var shade := 1.0-smoothstep(0.0,0.78,lift)
		_blur(foot,Vector3.RIGHT*r*1.93,Vector3.BACK*r*1.42,Color(SOOT,fade*shade*0.92))
		var center := foot+Vector3.UP*(r*0.53+lift)
		var rotation := Basis(Vector3(1,0.67,(i%3)-1).normalized(),i+(first+bounce*0.56)*(11+i))
		var x := rotation.x*r
		var z := rotation.z*r*0.73
		var y := rotation.y*r*0.60
		var v := center+x+z*0.12
		var w := center-x*0.45+z
		var q := center-x-z*0.83
		var cap := center+y+z*0.24
		var ink := Color(e.ground,fade)
		_facet(v,w,cap,ink)
		_facet(w,q,cap,ink)
		_facet(q,v,cap,ink)
		_facet(q,w,v,ink)

func _facet(a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
	var light := (b-a).cross(c-a).normalized().dot(SUN)
	_tri(a,b,c,tint.lightened(0.36*light) if light>0 else tint.darkened(-0.52*light))

func _puffs(e: Strike,t: float) -> void:
	var alpha := smoothstep(0.0,0.075,t)*(1.0-smoothstep(0.24,1.0,t))
	var haze := e.ground.lightened(0.48)
	var right := Vector3(1,0,-0.35).normalized()
	for i in e.dust.size():
		var dir := e.dust[i]
		var center := e.origin+dir*Vector3(1,0,1)*e.scale*(0.23+1.04*(1-pow(1.0-t,3.0)))
		center.y += dir.y*e.scale*sqrt(t)+0.03
		var r := e.scale*(0.13+0.075*(i%3)+t*0.28)
		_blur(center,right*r*1.42,Vector3.UP*r*0.82,Color(haze,alpha*(0.44 if e.paths.is_empty() else 0.30)))

