extends Node3D
## The Sovereign weaves luminous threads. The Source unfolds a cage of crystal.
## Rigid parts share baked vertex colors, with no geometry allocation during play.
const Clay = preload("res://pilgrimage3d/hero_mesh.gd")
const ABYSS := Color("100e26")
const DUSK := Color("38205d")
const IRIS := Color("7146aa")
const LILAC := Color("c597f7")
const PLUM := Color("501837")
const BLOOD := Color("ac2555")
const ROSE := Color("ff5673")
const GOLD := Color("e9ad55")
const CREAM := Color("fff2ad")
const JADE := Color("80f6e1")
const SIDES := [-1.0,1.0]

var _source := false
var _body: Node3D
var _head: Node3D
var _ring: Node3D
var _heart: Node3D
var _jaw: Node3D
var _wings: Array[Node3D] = []
var _limbs: Array[Node3D] = []

func _part(owner_node: Node3D, at: Vector3, clay: Clay, lit: bool = false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = clay.finish()
	if lit:
		var pigment := part.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
		pigment.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		part.material_override = pigment
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	owner_node.add_child(part)
	part.position = at
	return part

# Pointed plate with an asymmetric ridge. Facets stay visible in oblique views.
func _shard(clay: Clay, a: Vector3, b: Vector3, width: float, depth: float, tint: Color) -> void:
	var axis := (b-a).normalized()
	var lateral := Vector3(-axis.y,axis.x,0).normalized()
	if lateral.is_zero_approx():
		lateral = Vector3.RIGHT
	var normal := lateral.cross(axis).normalized()
	var pivot := a.lerp(b,0.42)
	var l := pivot+lateral*width
	var r := pivot-lateral*width
	var f := pivot+normal*depth
	var back := pivot-normal*depth
	for c: Vector3 in [f,back]:
		clay.tri(l,a,c,tint.darkened(0.32))
		clay.tri(a,r,c,tint.darkened(0.12))
		clay.tri(b,l,c,tint.lightened(0.18))
		clay.tri(r,b,c,tint)

func _halo(clay: Clay) -> void:
	var radius := 1.74 if _source else 1.33
	var count := 18 if _source else 24
	for i in count:
		var angle := TAU*i/count
		var half_span := 0.43*TAU/count
		var n := Vector3(cos(angle),sin(angle),0)
		if _source and i%4==0:
			continue
		for ring in (1 if _source else 2):
			var r := radius-ring*0.22
			var v1 := Vector3(cos(angle-half_span),sin(angle-half_span),0)
			var v2 := Vector3(cos(angle+half_span),sin(angle+half_span),0)
			var thick := 0.068 if _source else 0.03
			clay.quad(v1*r,v2*r,v2*(r+thick),v1*(r+thick),GOLD if ring==0 else LILAC)
		if _source or i%3 == 0:
			_shard(clay,n*(radius-0.15),n*(radius+0.20),0.075,0.05,CREAM if _source else LILAC)
		else:
			_shard(clay,n*(radius-0.03),n*(radius+0.11),0.026,0.03,GOLD)

func _source_feet(clay: Clay) -> void:
	for side: float in SIDES:
		var foot := Vector3(0.70*side,0.18,0.07)
		var knee := Vector3(0.79*side,1.05,0.25)
		clay.tube([foot,knee,Vector3(0.38*side,1.94,0)],[0.22,0.31,0.43],PLUM,9)
		_shard(clay,foot+Vector3(0,0,0.13),knee+Vector3(side*0.16,0.46,0.14),0.33,0.27,BLOOD)
		_shard(clay,foot+Vector3(0,0,0.22),knee+Vector3(0,0.23,0.34),0.065,0.06,GOLD)
		clay.ell(foot,Vector3(0.36,0.19,0.36),DUSK)
		for j in range(-1,2):
			var toe := foot+Vector3(j*0.2,-0.02,0.18)
			clay.tube([toe,toe+Vector3(0,0.01,0.21),toe+Vector3(j*0.09,-0.14,0.48)],[0.13,0.11,0.01],GOLD)

func _robe(clay: Clay) -> void:
	for i in 14:
		var t := TAU*i/14.0
		var dir := Vector3(sin(t),0,cos(t))
		var tangent := Vector3(-dir.z,0,dir.x)
		var hem := dir*(1.14+0.15*sin(3*t))+tangent*0.32
		hem.y = -2.57+0.34*cos(5*t)
		var mid := 0.91*dir+Vector3.DOWN*1.46
		var start := dir*0.55+Vector3.DOWN*0.31
		var color := DUSK if i%2==0 else ABYSS
		_shard(clay,start,hem,0.32,0.21,color)
		clay.tube([start,mid,hem],[0.25,0.23,0.009],color,6)
		clay.tube([start+dir*0.24,mid+dir*0.23,hem],[0.035,0.033,0.002],IRIS if i%3 else GOLD,4)

func _torso(clay: Clay) -> void:
	var trim := BLOOD if _source else IRIS
	clay.loft([[-1.61,0.40,0.36,0,-0.13],[-1.24,0.69,0.52,0,0],
		[-0.74,0.59,0.45,0,0],[0.18,0.99,0.60,0,0],[0.61,1.05,0.51,0,-0.04],
		[0.89,0.36,0.32,0,0]],PLUM if _source else ABYSS,12)
	for side: float in SIDES:
		for i in 4:
			var v := 0.60-i*0.36
			var ridge := [Vector3(side*(1.26-i*0.15),v+0.16,0),Vector3(side*0.66,v-0.15,0.51),Vector3(0,v-0.48,0.63-i*0.025)]
			clay.tube(ridge,[0.04,0.145,0.07],trim,6)
			for j in ridge.size():
				ridge[j] += Vector3(0,0.07,0.10)
			clay.tube(ridge,[0.005,0.027,0.024],GOLD if not _source or i%2==0 else ROSE,5)
		_shard(clay,Vector3(0,0.10,0.61),Vector3(1.46*side,1.06,0),0.32,0.24,trim)
		_shard(clay,Vector3(side*0.52,0.48,0.64),Vector3(1.43*side,1.11,0.05),0.068,0.06,GOLD)
	_shard(clay,Vector3(0,-0.82,0.56),Vector3(0,0.92,0.55),0.51,0.26,DUSK)
	_shard(clay,Vector3(0,-0.68,0.66),Vector3(0,0.82,0.64),0.39,0.25,GOLD)
	_shard(clay,Vector3(0,-0.59,0.75),Vector3(0,0.71,0.74),0.32,0.24,ROSE if _source else IRIS)

func _face(clay: Clay) -> void:
	if _source:
		clay.loft([[-0.10,0.42,0.29,0,0.12],[0.24,0.55,0.54,0,0.14],
			[0.74,0.68,0.65,0,0.08],[1.22,0.51,0.42,0,-0.09],[1.47,0.10,0.15,0,-0.2]],PLUM,8)
		for side: float in SIDES:
			_shard(clay,Vector3(0,0.49,0.83),Vector3(side*0.74,1.14,0.20),0.37,0.19,IRIS)
			_shard(clay,Vector3(0.40*side,0.58,0.05),Vector3(1.05*side,1.89,-0.34),0.22,0.23,GOLD)
			_shard(clay,Vector3(0,0.51,0.86),Vector3(0.68*side,0.78,0.49),0.047,0.055,ROSE)
		clay.ell(Vector3(0,0.20,0.57),Vector3(0.48,0.38,0.29),ABYSS)
		_teeth(clay,0.47,-1.0)
	else:
		clay.loft([[-0.16,0.34,0.36,0,0],[0.26,0.61,0.55,0,0],
			[0.88,0.56,0.50,0,0],[1.21,0.34,0.29,0,-0.09],[1.52,0.025,0.03,0.14,-0.41]],IRIS,10)
		clay.ell(Vector3(0,0.54,0.28),Vector3(0.50,0.62,0.39),ABYSS)
		for side: float in SIDES:
			clay.tube([Vector3(0,1.26,0.20),Vector3(0.44*side,0.88,0.35),Vector3(0.57*side,0.39,0.31),Vector3(0.29*side,-0.15,0.51)],[0.02,0.055,0.045,0.01],GOLD)

func _teeth(clay: Clay, height: float, sign_y: float) -> void:
	for i in range(-3,4):
		var root := Vector3(i*0.122,height,0.82-0.012*i*i)
		var tip := root+Vector3(-0.01*i,(0.14+0.071*(i%2))*sign_y,0.075)
		clay.tube([root,tip],[0.074,0.003],CREAM,5)

func _stars(clay: Clay, center: Vector3, length: float, shade: Color) -> void:
	for axis: Vector3 in [Vector3.UP,Vector3.RIGHT,Vector3.BACK]:
		var half := axis*length*(1.0 if axis.y>0 else 0.64)
		_shard(clay,center-half,center+half,length*0.15,length*0.12,shade)
	clay.ell(center,Vector3.ONE*length*0.22,CREAM,Vector3.ZERO,7)

func _wing(clay: Clay, side: float) -> void:
	if _source:
		for i in 6:
			var root := Vector3(0.11*i*side,-0.09*i,0)
			var tip := Vector3((0.51+i*0.44)*side,2.32-i*0.44,-0.68-0.21*sin(i))
			_shard(clay,root,tip,0.30,0.23,IRIS if i%2==0 else BLOOD)
			_shard(clay,root+Vector3(0,0,0.27),tip,0.053,0.04,ROSE if i%2==0 else CREAM)
	else:
		for i in 3:
			var q := Vector3((1.62+0.31*i)*side,1.06-1.17*i,-0.2)
			var path := [Vector3.ZERO,Vector3(side*0.94,-0.17-i*0.32,-0.31),q]
			clay.tube(path,[0.135,0.105,0.04],DUSK,6)
			clay.tube([Vector3(0.1,0.4,0),q,Vector3(2.28*side,-1.09,-0.32)],[0.016],GOLD if i%2==0 else JADE,4)
			_shard(clay,q-Vector3.UP*0.46,q+Vector3.UP*0.59,0.19,0.18,LILAC)
			_shard(clay,q+Vector3(0,-0.28,0.17),q+Vector3(0,0.33,0.17),0.11,0.10,GOLD)

func _arm(clay: Clay, side: float) -> void:
	var wrist := Vector3(0.88*side,-1.10,0.98)
	if _source:
		clay.tube([Vector3.ZERO,Vector3(0.74*side,-0.45,0.18),wrist],[0.34,0.29,0.17],PLUM,8)
		_shard(clay,Vector3(0,-0.47,0.03),Vector3(0.83*side,0.68,-0.12),0.45,0.47,BLOOD)
		_shard(clay,wrist,Vector3(0.57*side,-0.11,0.31),0.38,0.41,IRIS)
		_shard(clay,wrist,Vector3(1.22*side,0.02,0.19),0.22,0.23,BLOOD)
		clay.ell(wrist,Vector3(0.26,0.24,0.25),BLOOD)
		for i in 4:
			var knuckle := wrist+Vector3((i-1.5)*side*0.12,0,0.11)
			var joint := knuckle+Vector3((i-1.5)*side*0.10,-0.19,0.27)
			var tip := joint+Vector3(-side*0.15,-0.33,-0.02)
			clay.tube([knuckle,joint,tip],[0.08,0.085,0.04],PLUM,6)
			clay.tube([tip,tip-Vector3(0.13*side,0.11,0.21)],[0.065,0.004],CREAM,5)
	else:
		clay.tube([Vector3.ZERO,Vector3(0.73*side,-0.54,-0.18),wrist,wrist+Vector3(0.41*side,0.28,0.27),wrist+Vector3(0.50*side,0.66,0.41)],[0.25,0.27,0.16,0.09,0.004],DUSK,8)
		for i in 3:
			var gem := wrist+Vector3(-0.05*side*i,0.12*i,-0.25*i)
			_shard(clay,gem-Vector3.UP*0.15,gem+Vector3.UP*0.17,0.23,0.22,GOLD if i%2==0 else LILAC)

func configure(id: String) -> void:
	for child: Node in get_children():
		child.free()
	_wings.clear()
	_limbs.clear()
	_source = id == "source"
	var clay := Clay.new()
	if _source:
		_source_feet(clay)
		_part(self,Vector3.ZERO,clay)
	else:
		_robe(clay)
	_torso(clay)
	_body = _part(self,Vector3.UP*3.0,clay)
	_halo(clay)
	_ring = _part(_body,Vector3(0,0.91 if _source else 0.53,-0.87),clay,true)
	_face(clay)
	_head = _part(_body,Vector3(0,0.88 if _source else 0.56,0.03),clay)
	if _source:
		clay.ell(Vector3(0,0,0.48),Vector3(0.45,0.17,0.41),BLOOD)
		_teeth(clay,0.11,1.0)
		_jaw = _part(_head,Vector3(0,-0.17,0),clay)
	else:
		_stars(clay,Vector3(0,0.57,0.70),0.31,JADE)
		_part(_head,Vector3.ZERO,clay,true)
	for side: float in SIDES:
		_wing(clay,side)
		_wings.append(_part(_body,Vector3(side*0.66,0.38,-0.41),clay))
		_arm(clay,side)
		_limbs.append(_part(_body,Vector3(side*0.89,0.35,0.07),clay))
	_stars(clay,Vector3.ZERO,0.30,CREAM if _source else JADE)
	_heart = _part(_body,Vector3(0,0,1.00),clay,true)
	pose(0.0,"ready",0.0,1,0.0,false)

func pose(time: float,state: String,phase: float,stage: int,hit: float,reduced: bool) -> void:
	var t := 0.0 if reduced else time
	var wind := smoothstep(0.0,0.83,phase) if state=="tell" else 0.0
	var impact := 0.0
	if state=="strike":
		wind = 1.0-smoothstep(0.0,0.28,phase)
		impact = (1.0-wind)*(1.0-0.39*smoothstep(0.38,1.0,phase))
	elif state=="rest":
		impact = 0.61*(1.0-smoothstep(0.0,0.25,phase))
	var bow := 1.0 if state=="stunned" else 0.0
	var fall := smoothstep(0.0,1.0,phase) if state=="death" else 0.0
	var ascend := sin(phase*PI) if state=="shift" else 0.0
	var sway := sin(1.72*t)
	var force := 0.54 if reduced else 1.0
	_body.position.y = 3.0+sway*(0.041 if _source else 0.098)+force*(0.11*wind-0.085*impact+ascend*0.13)
	_body.rotation.x = force*(impact*0.16-wind*0.11+bow*0.17-hit*0.17)
	_body.rotation.y = force*(wind*0.23-impact*0.21)+0.06*sway
	_head.rotation.x = force*(0.12*wind+0.26*bow-0.22*hit+0.47*fall)
	_head.rotation.y = -0.55*_body.rotation.y
	if _source:
		_jaw.rotation.x = 0.03+0.22*wind+0.28*impact+0.04*sway
	_ring.rotation.z = t*(0.11 if _source else -0.18)+wind*0.08
	_ring.rotation.x = -0.15+sway*0.06
	_ring.scale = Vector3.ONE*(1.0+ascend*0.18-fall*0.64)
	_heart.scale = Vector3.ONE*(0.89+0.07*sin(t*4.5)+0.05*stage+force*(0.74*wind+0.57*impact+hit)-0.8*fall)
	for i in 2:
		var sign_x: float = SIDES[i]
		var wave := sin(t*2.2+i*0.8)
		var wing := _wings[i]
		wing.rotation.y = sign_x*(0.33+0.09*wave+force*(0.3*wind-0.55*impact+0.52*fall))
		wing.rotation.z = sign_x*(0.06*wave+0.06*(stage-1)+force*(0.21*wind-0.28*impact+0.22*ascend-0.83*fall))
		var arm := _limbs[i]
		var lead := 1.0 if i==stage%2 else 0.68
		arm.rotation.z = sign_x*(0.06*wave+force*(0.53*wind-0.39*bow-0.58*fall))
		arm.rotation.x = force*lead*(-0.69*wind-1.08*impact+0.34*hit)+0.08*wave
		arm.rotation.y = sign_x*force*lead*(0.49*wind-0.85*impact)
