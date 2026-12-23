extends MeshInstance3D
## One unlit, depth-tested batch. The stripes project each dangerous rectangle
## onto the ground; high attacks also show the height of their lower edge.
const State = preload("res://core/state.gd")
const Patterns = preload("res://arena/patterns.gd")
const Catalog = preload("res://combat/catalog.gd")
const TEAL := Color("#77ffdc")
const BRASS := Color("#ffd67c")
const PAPER := Color("#fff4ca")
const ALERT := Color("#ff7139")
const RED := Color("#eb3923")
const LEVEL := 0.074
const UNIT := 22.0
var _mesh := ImmediateMesh.new()
var _ink := StandardMaterial3D.new()
var _circle := PackedVector3Array()
var _quiet := false

func _init() -> void:
	_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ink.vertex_color_use_as_albedo = true
	_ink.vertex_color_is_srgb = true
	_ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ink.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_ink.render_priority = 8
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 33:
		var angle := TAU*i/32.0
		_circle.append(Vector3(cos(angle),0,sin(angle)))

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,ink: Color) -> void:
	_mesh.surface_set_color(ink)
	_mesh.surface_add_vertex(a)
	_mesh.surface_add_vertex(b)
	_mesh.surface_add_vertex(c)
	_mesh.surface_add_vertex(a)
	_mesh.surface_add_vertex(c)
	_mesh.surface_add_vertex(d)

func _line(a: Vector3,b: Vector3,width: float,ink: Color) -> void:
	var axis := (b-a).cross(Vector3(0.35,0.74,1.0)).normalized()*width*0.5
	_quad(a-axis,a+axis,b+axis,b-axis,ink)

func _ring(at: Vector3, radius: float, width: float, tint: Color, upright := false) -> void:
	var inner := maxf(0.0,radius-width)
	for i in 32:
		var x := _circle[i]
		var y := _circle[i+1]
		if upright:
			x = Vector3(0,x.x,x.z)
			y = Vector3(0,y.x,y.z)
		_quad(at+x*radius,at+y*radius,at+y*inner,at+x*inner,tint)

func _feet(at: Vector3, span: float, tint: Color, lit: bool, ledges: Array[Rect2]) -> void:
	# The tight core of a contact shadow dissolves first on a jump. Stand on
	# the platform that actually supports this fighter, not the tiles below.
	var base := Vector3(at.x,LEVEL,at.z)
	for ledge: Rect2 in ledges:
		if at.x*UNIT<ledge.position.x or at.x*UNIT>ledge.end.x:
			continue
		var height := (Patterns.GROUND-ledge.position.y)/UNIT
		if at.y>=height-0.01:
			base.y = height+LEVEL
	var near := 1.0-smoothstep(0.0,2.4,maxf(0.0,at.y-base.y))
	var radii := Vector3(span*1.08,0,span*0.82)
	for i in 32:
		var a := _circle[i]*radii
		var b := _circle[i+1]*radii
		for j in 4:
			var fraction := j/4.0
			var outer := (j+1)/4.0
			var shade := (0.22+0.52*near)*pow(1.0-fraction,1.35)
			_quad(base+a*fraction,base+b*fraction,base+b*outer,base+a*outer,Color(0.044,0.026,0.068,shade))
		if lit or i%8<6:
			var edge := 0.08 if lit else 0.045
			_quad(base+a,base+b,base+b*(1.0-edge),base+a*(1.0-edge),Color(tint,0.97 if lit else 0.54))

func _sweep(at: Vector3, direction: float, radius: float, t: float, color: Color, heavy: bool) -> void:
	if t<0.32 or t>0.83:
		return
	var power := sin(PI*(t-0.32)/0.51)
	var ray := lerpf(-0.72,1.3,(t-0.32)/0.51)
	var last := Vector3.ZERO
	var last_inner := Vector3.ZERO
	for i in 19:
		var p := i/18.0
		var angle := ray-(1-p)*(1.25 if not _quiet else 0.56)
		var dir := Vector3(direction*cos(angle),-0.27*sin(angle),sin(angle))
		var outer := at+dir*radius
		var inner := outer-dir*(sin(p*PI)*power*(0.28 if heavy else 0.135)+0.025)
		if i:
			_quad(last,outer,inner,last_inner,Color(color,power*p*0.88))
			_line(last,outer,0.042,Color(PAPER,power*p))
		last = outer
		last_inner = inner

func _zone(zone: Rect2, origin: Vector3, kind: String, t: float, active: bool, accent: Color) -> void:
	var left := zone.position.x/UNIT
	var end := zone.end.x/UNIT
	var low := (Patterns.GROUND-zone.end.y)/UNIT
	var high := (Patterns.GROUND-zone.position.y)/UNIT
	var h := LEVEL+0.01
	var p := Vector3(left,h,-1.15)
	var q := Vector3(end,h,-1.15)
	var r := Vector3(end,h,1.15)
	var u := Vector3(left,h,1.15)
	var ink := PAPER if active else ALERT
	_quad(p,q,r,u,Color(RED,0.52 if active else 0.16+0.17*t))
	_line(p,q,0.055,ink)
	_line(u,r,0.072,ink)
	_line(p,u,0.07,ink)
	_line(q,r,0.07,ink)
	var pieces := ceili((end-left)/0.54)
	for i in pieces:
		var x := left+i*0.54
		_line(Vector3(x,h,1.11),Vector3(minf(x+0.35,end),h,0.71),0.065,ink)
	var center := (p+r)*0.5
	# A second line fills from the centre towards the limits of the warning.
	var extent := (end-left)*0.5*(1.0 if active else t)
	_line(center+Vector3(-extent,0,0.98),center+Vector3(extent,0,0.98),0.08,LIGHT_COLOR)
	if low>0.05:
		_line(Vector3(left,low,0.25),Vector3(end,low,0.25),0.064,ink)
		_line(Vector3(left,low+0.14,-0.26),Vector3(end,low+0.14,-0.26),0.12,Color(accent,0.8))
	if not active and kind in ["rain","drop"]:
		var pos := origin.lerp(center,t)+Vector3.UP*(3.2*sin(t*PI))
		var span := 0.18 if kind=="rain" else 0.39
		_ring(pos,span,span,ink,true)
		_line(pos+Vector3.UP*span,pos-Vector3.UP*span,span,PAPER)
	if not active:
		return
	var pulse := 0.8 if _quiet else 0.32+0.64*sin(t*PI)
	if kind in ["low","high","flood","dash","mirror","blow"]:
		var across := Vector3.UP*(low+minf((high-low)*0.55,0.43))
		_quad(p+across,q+across,r+across,u+across,Color(accent,pulse*0.33))
		_line(p+across,q+across,0.16,Color(PAPER,pulse))
	else:
		for i in pieces:
			var x := left+i*0.54
			var tip := Vector3(x+0.11,minf(high,(0.63+0.48*(i%3))*pulse),-0.12)
			_quad(Vector3(x,h,-0.25),tip,Vector3(minf(x+0.5,end),h,-0.22),Vector3(x,h,-0.25),Color(accent,0.7))
			_line(Vector3(x,h,-0.26),tip,0.04,Color(PAPER,pulse))
		if end-left<7:
			_line(center,center+Vector3.UP*high*pulse,0.085,Color(PAPER,pulse))
			_ring(center,0.5+t,0.07,Color(ink,1.0-t))

const LIGHT_COLOR := Color("#ffe0a8")

func refresh(s: State, player: Vector3, foe: Vector3, attack: float, phase: float, quiet: bool) -> void:
	_quiet = quiet
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_ink)
	var a := s.arena
	var accent := Color(Patterns.FOES[a.id][5])
	var bulk := float(Patterns.FOES[a.id][3])/UNIT
	var chest := player+Vector3.UP*0.95
	var target := foe+Vector3.UP*minf(1.35,float(Patterns.FOES[a.id][4])/(2*UNIT))
	var ledges := Patterns.ledges(a)
	_feet(player,0.57,TEAL,a.iframes>0.0 or a.guard,ledges)
	_feet(foe,maxf(0.63,bulk*0.55),accent,a.expose>0,ledges)
	if a.state in ["tell","strike"]:
		var kind: String = Patterns.MOVES[a.move][1]
		for zone: Rect2 in a.zones:
			_zone(zone,target,kind,phase,a.state=="strike",accent)
		if a.pocket>0:
			_ring(Vector3(a.pocket/UNIT,LEVEL,0),1.46,0.13,BRASS)
		if _quiet and a.duel and kind in ["low","high","dash","blow","mirror"]:
			var swing := lerpf(0.55,0.82,phase) if a.state=="strike" else 0.37*smoothstep(0,0.54,phase)+0.18*smoothstep(0.83,1.0,phase)
			_sweep(target,a.face_boss,2.15,swing,ALERT,true)
	if a.guard or a.counter>0 or a.iframes>0:
		var p := chest+Vector3(a.facing*0.52,-0.20 if a.duck else 0.0,0.05)
		_ring(p,0.72,0.052,TEAL if a.parry>0 or a.counter>0 else BRASS,true)
		_ring(p,0.685,0.7,Color(TEAL,0.17),true)
	if a.action!="":
		if s.weapon in Catalog.RANGED:
			if a.struck and _quiet:
				var start := Vector3(a.origin_fx.x/UNIT,(Patterns.GROUND-a.origin_fx.y)/UNIT,player.z)
				var end := Vector3(a.impact.x/UNIT,(Patterns.GROUND-a.impact.y)/UNIT,foe.z)
				var t := clampf((a.t_action-a.windup)/0.17,0,1)
				_line(start.lerp(end,t),end,0.085,Color(TEAL if s.weapon in Catalog.MAGIC else BRASS,1.0-t))
		elif _quiet:
			_sweep(chest,a.aim,a.range/UNIT,attack,BRASS,a.action=="heavy")
	if a.echo_fx>0:
		_line(Vector3(a.spirit.x/UNIT,(Patterns.GROUND-a.spirit.y)/UNIT,player.z),target,0.07,TEAL)
	for spark: Dictionary in a.echoes:
		_ring(Vector3(spark.p.x/UNIT,(Patterns.GROUND-spark.p.y)/UNIT,player.z),0.12,0.12,TEAL,true)
	if a.confluence>0:
		for i in 5:
			var dir := _circle[i*6]
			_line(chest+dir*0.83,target+dir*a.confluence,0.077,Color(Patterns.SIGILS[i],0.9))
	_mesh.surface_end()
