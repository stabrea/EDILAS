extends MeshInstance3D
## History of the actual edges of both weapons. Closed-form interpolation
## fills short frame intervals without querying or advancing the simulation.
const State = preload("res://core/state.gd")
const Catalog = preload("res://combat/catalog.gd")
const Patterns = preload("res://arena/patterns.gd")
const Pilgrim = preload("res://pilgrimage3d/hero.gd")
const EDGE := Color("#fff9ce")
const DAWN := Color("#ff973c")
const COAL := Color("#ff4619")
const TIDE := Color("#58fff0")
const ARCANE := Color("#bd8eff")
const VIEW := Vector3(0.35,0.74,1.0)
const STEP := 22.0
const KEEP := 0.148
const WARM := 0.25
const HAND := Vector3(0,-0.076,0.12)
const TIP := Vector3(0,-0.076,0.93)
const BIT := Vector3(0,-0.268,0.544)

class Sweep:
	var stamps := PackedFloat64Array()
	var edges := PackedVector3Array()
	var roots := PackedVector3Array()
	var centers := PackedVector3Array()
	var phase := 0.0
	var force := false

	func clear() -> void:
		stamps.clear()
		edges.clear()
		roots.clear()
		centers.clear()
		phase = 0.0

	func record(actor: Pilgrim, t: float, p: float, active: bool, heavy: bool) -> void:
		while not stamps.is_empty() and (t-stamps[0]>KEEP or stamps.size()>14):
			stamps.remove_at(0)
			edges.remove_at(0)
			roots.remove_at(0)
			centers.remove_at(0)
		if not active or p<0.225 or p>0.77:
			return
		if p<phase-0.01 or (not stamps.is_empty() and actor.position.distance_squared_to(centers[-1]-Vector3.UP*1.17)>2.56):
			clear()
		if not stamps.is_empty() and t<=stamps[-1]:
			return
		phase=p
		force=heavy
		var arm:=actor._weapon.global_transform
		var tip:=arm*(BIT if actor._weapon_name=="axe" else TIP)
		var hilt:=arm*HAND
		stamps.append(t)
		centers.append(actor.position+Vector3.UP*1.17)
		roots.append(hilt)
		edges.append(tip)

var lead := Sweep.new()
var rival := Sweep.new()
var _batch := ImmediateMesh.new()
var _paint := StandardMaterial3D.new()
var _pool := OmniLight3D.new()
var _last := -1.0
var _shot_start := -1.0
var _last_hit := 0.0
var _last_hurt := 0.0
var _last_counter := 0.0
var _was_connected := false
var _burst := -2.0
var _spark := Vector3.ZERO
var _accent := DAWN
var _force := 1.0
var _dir := 1.0
var _parry := false
var _ranged := false
var _ray_start := Vector3.ZERO
var _ray_end := Vector3.ZERO
var _ray_time := -1.0
var _ray_tint := TIDE
var _beam := false
var _open := false
var _mobile := OS.has_feature("mobile")
var _view := VIEW.normalized()
var _right := Vector3.UP.cross(VIEW).normalized()
var _up := _view.cross(_right)

func _init() -> void:
	name = "BladeLight"
	mesh = _batch
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_paint.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_paint.render_priority = 9
	_pool.name = "ReflectedLight"
	_pool.omni_range = 2.65
	_pool.omni_attenuation = 1.26
	_pool.shadow_enabled = false
	_pool.hide()
	add_child(_pool)

func _draw_quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color,alpha:float,end_alpha:float) -> void:
	if alpha<0.003 and end_alpha<0.003:return
	if not _open:
		_batch.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_paint)
		_open=true
	_batch.surface_set_color(Color(col,alpha))
	_batch.surface_add_vertex(a)
	_batch.surface_set_color(Color(col,end_alpha))
	_batch.surface_add_vertex(b)
	_batch.surface_add_vertex(c)
	_batch.surface_set_color(Color(col,alpha))
	_batch.surface_add_vertex(a)
	_batch.surface_set_color(Color(col,end_alpha))
	_batch.surface_add_vertex(c)
	_batch.surface_set_color(Color(col,alpha))
	_batch.surface_add_vertex(d)

func _streak(p:Vector3,q:Vector3,w:float,col:Color,a:float,b:float,end_width:=1.0) -> void:
	var normal := (q-p).cross(_view).normalized()*w*0.5
	_draw_quad(p-normal,q-normal*end_width,q+normal*end_width,p+normal,col,a,b)

func _trail(h: Sweep, t:float, tint:Color) -> void:
	if h.edges.size()<2:return
	var tail := h.edges[0]
	var shaft := (tail-h.roots[0]).normalized()
	var prior := 0.0
	var peak := 1.0 if h.force else 0.77
	for k in range(1,h.edges.size()):
		var v := h.edges[k-1]-h.centers[k-1]
		var u := h.edges[k]-h.centers[k]
		var elapsed := maxf(0.001,h.stamps[k]-h.stamps[k-1])
		var speed := clampf((v.distance_to(u)/elapsed-1.4)*0.13,0.0,1.0)
		var n := clampi(ceili(v.distance_to(u)*6),1,6 if _mobile else 11)
		for i in range(1,n+1):
			var part := float(i)/n
			var next := h.centers[k-1].lerp(h.centers[k],part)+v.slerp(u,part)
			var edge := (next-h.roots[k-1].lerp(h.roots[k],part)).normalized()
			var age := t-lerpf(h.stamps[k-1],h.stamps[k],part)
			var gain := (1.0-smoothstep(0.0,KEEP,age))*speed*peak
			var width := 0.27 if h.force else 0.185
			# Colour falls off towards the grip. Two separated filaments
			# keep the outline legible against both snow and black rock.
			_draw_quad(tail,next,next-edge*width,tail-shaft*width,tint,prior*0.17,gain*0.17)
			_streak(tail,next,0.104,tint,prior*0.41,gain*0.41)
			_streak(tail,next,0.026,EDGE,prior*0.92,gain*0.92)
			_streak(tail-shaft*0.08,next-edge*0.08,0.016,tint,prior*0.68,gain*0.68)
			_streak(tail+shaft*0.058,next+edge*0.058,0.009,tint,prior*0.57,gain*0.57)
			if h.force and not _mobile:
				_streak(tail-shaft*0.197,next-edge*0.197,0.012,tint,prior*0.74,gain*0.74)
			tail=next
			shaft=edge
			prior=gain

func _glow(at:Vector3,radius:float,tint:Color,energy:float) -> void:
	for i in 12:
		var ang := TAU*float(i)/12.0
		var n := ang+TAU/12.0
		var e := _right*cos(ang)+_up*sin(ang)
		var f := _right*cos(n)+_up*sin(n)
		_draw_quad(at,at+radius*e,at+radius*f,at,tint,energy,0.0)

func _contact(t:float) -> void:
	var age:=t-_burst
	if age<0.0 or age>0.39:return
	var origin:=_spark+_view*0.105
	var shine:=1.0-smoothstep(0.0,0.13,age)
	if shine>0.005:
		_glow(origin,0.43*_force,_accent,0.62*shine)
		_glow(origin,0.16*_force,EDGE,shine)
		for i in 6:
			var ang:=i*PI/3.0+0.32
			var ray:=(_right*cos(ang)+_up*sin(ang))*_force*(0.47 if i%3 else 0.80)
			_streak(origin,origin+ray*sqrt(shine),0.073,EDGE,shine,0.0,0.03)
	var n:=13 if _mobile else (31 if _parry or _force>1.0 else 20)
	for i in n:
		var f:=fmod(0.618034*i+0.17,1.0)
		var life:=0.139+0.228*f
		if age>=life:continue
		var a:=age/life
		var theta:=(float(i)*2.39996+0.28)
		var vel:=(_right*(_dir*(0.27+cos(theta)))+_up*(sin(theta)+0.4)+_view*(0.23*sin(theta*4.7))) * (2.0+4.6*f)*_force
		var pos:=origin+vel*(age+0.016)-Vector3.UP*(7.3*age*age)
		var drift:=vel-Vector3.UP*14.6*age
		var tip:=pos+drift*(0.044-0.034*a)
		if pos.y<0.08:continue
		var fade:=1.0-a*a
		_streak(pos,tip,(0.012+0.018*f)*fade,_accent,fade*0.36,fade,0.42)
		if i%3!=1:
			_streak(pos.lerp(tip,0.6),tip,0.013*fade,EDGE,0.85*fade,fade,0.4)
	if _parry:
		# The returning spark breaks into separate arcs, never a hazard ring.
		for i in 22:
			if i%6==1:continue
			var sweep:=i*TAU/22+age*3
			var r:float=0.13+0.67*(1-pow(1.0-age/0.39,3))
			var e:=origin+(_right*cos(sweep)+_up*sin(sweep))*r
			var f:=origin+(_right*cos(sweep+0.28)+_up*sin(sweep+0.28))*r
			_streak(e,f,0.035,_accent,0.75*(1.0-age/0.39),0.23*(1.0-age/0.39))

func _ranged_stroke(t:float) -> void:
	var age := t-_ray_time
	if age<0 or age>0.18:return
	var span:=_ray_start.distance_to(_ray_end)
	if span<0.15:return
	var axis:=(_ray_end-_ray_start).normalized()
	var side:=axis.cross(_view).normalized()
	var rise:=axis.cross(side)
	var phase:=age/0.18
	var value:=1.0-phase
	var start:=_ray_start.lerp(_ray_end,phase*phase)
	_streak(start,_ray_end,0.112,_ray_tint,value*0.26,value*0.48)
	_streak(start,_ray_end,0.025,EDGE,value*0.35,value)
	if not _beam:return
	var last:=start
	for i in range(1,25):
		var p:=float(i)/24.0
		var angle:=p*TAU*3+8*phase
		var next:=start.lerp(_ray_end,p)+(side*sin(angle)+rise*cos(angle))*sin(PI*p)*0.124*value
		_streak(last,next,0.019,_ray_tint,0.73*value,0.73*value)
		last=next

func clear() -> void:
	lead.clear()
	rival.clear()
	_batch.clear_surfaces()
	_pool.hide()
	_burst=-2.0
	_ray_time=-1.0
	_ranged=false
	_shot_start=-1.0
	_last=-1.0

func sync(s:State, actor:Pilgrim, foe:Node3D, p:float, motion:float, quiet:bool) -> void:
	var a:=s.arena
	var t:float=a.time
	if quiet or t<_last or t-_last>0.25 or not is_visible_in_tree():clear()
	if not quiet and t==_last:return
	var first:=_last<0.0
	var age:float=t-a.t_action
	if a.action!="" and absf(age-_shot_start)>0.045:
		lead.clear()
		_ranged=false
		_shot_start=age
	var parried:bool=not first and a.counter>_last_counter
	var incoming:bool=not first and a.hurt>_last_hurt
	var outgoing:bool=not first and a.hit>_last_hit
	var blocked:bool=not first and a.connected and not _was_connected and a.guard and a.iframes<=0 and a.hurt<=0.0
	_last_hit=a.hit
	_last_hurt=a.hurt
	_last_counter=a.counter
	_was_connected=a.connected
	if quiet:return
	_last=t
	_open=false
	_batch.clear_surfaces()
	_pool.hide()
	var cast:=s.weapon in Catalog.RANGED
	var swing:bool=a.action!="" and a.dash<=0 and not a.guard and a.state!="death" and not (a.state=="shift" and a.duel)
	var heavy:bool=a.action=="heavy"
	lead.record(actor,t,p,swing and not cast,heavy)
	if foe is Pilgrim:
		rival.record(foe as Pilgrim,t,motion,motion>0.0,true)
	_trail(lead,t,DAWN)
	_trail(rival,t,COAL)
	if not first and cast and swing and a.struck and not _ranged:
		_beam=s.weapon in Catalog.MAGIC
		_ray_tint=ARCANE if _beam else TIDE
		_ray_time=t
		_ray_start=actor._weapon.global_transform*(Vector3(0,-0.076,0.76) if _beam else HAND)
		_ray_end=Vector3(a.impact.x/STEP,(Patterns.GROUND-a.impact.y)/STEP,foe.position.z)
	_ranged=cast and swing and a.struck
	_ranged_stroke(t)
	if parried or incoming or outgoing or blocked:
		_burst=t
		_dir=-float(a.facing) if incoming or blocked else float(a.facing)
		_parry=parried
		_force=1.27 if parried else (1.18 if heavy and outgoing else 0.82)
		_accent=TIDE if parried or blocked else COAL if incoming else _ray_tint if cast else DAWN
		if incoming or parried or blocked:
			_spark=actor.position+Vector3(a.facing*0.39,0.64 if a.duck else 1.12,0.0)
		else:
			var size_y:float=Patterns.FOES[a.id][4]/STEP
			var span:float=Patterns.FOES[a.id][3]*0.32/STEP
			_spark=foe.position+Vector3(-_dir*minf(span,absf(actor.position.x-foe.position.x)*0.4),clampf(actor.position.y+1-foe.position.y,0.44,maxf(0.65,size_y*0.82)),0.22)
			if cast and swing:_spark=_ray_end+_view*0.28
	_contact(t)
	if _open:_batch.surface_end()
	var after:=t-_burst
	if after>=0 and after<WARM:
		_pool.position=_spark+_view*0.55
		_pool.light_color=_accent
		_pool.light_energy=_force*1.88*pow(1.0-after/WARM,2.0)
		_pool.show()
	elif swing and p>0.26 and p<0.73 and not lead.edges.is_empty() and not cast:
		_pool.position=lead.edges[-1]
		_pool.light_color=DAWN
		_pool.light_energy=1.31*sin(PI*(p-0.26)/0.47)
		_pool.show()
