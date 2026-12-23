extends Node3D
## Rooted guardians. Their silhouettes and pigments follow the original arena art.
## Each moving part owns one vertex-painted surface, built only on encounter entry.
const Sculpt = preload("res://pilgrimage3d/hero_mesh.gd")
const BARK := Color("72413b")
const DARK := Color("321e30")
const RUSH := Color("b97239")
const STRAW := Color("f5c574")
const WINE := Color("802841")
const SCARLET := Color("d3414c")
const MOSS := Color("395341")
const SAGE := Color("759745")
const LIME := Color("d6ff83")
const PLUM := Color("3e265f")
const VIOLET := Color("7944ae")
const LILAC := Color("df96fa")

var _dryad := false
var _spine: Node3D
var _head: Node3D
var _feet: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _tips: Array[Node3D] = []
var _light: StandardMaterial3D

func _part(parent: Node3D, label: String, at: Vector3, sculpt: Sculpt, lit: bool = false) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.mesh = sculpt.finish()
	model.name = label
	model.position = at
	if lit:
		model.material_override = _light
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(model)
	return model

func configure(id: String) -> void:
	for child: Node in get_children():
		child.free()
	_arms.clear()
	_feet.clear()
	_tips.clear()
	_dryad = id == "blight"
	_light = StandardMaterial3D.new()
	_light.vertex_color_use_as_albedo = true
	_light.vertex_color_is_srgb = true
	_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_light.cull_mode = BaseMaterial3D.CULL_DISABLED
	if _dryad:
		_blight()
	else:
		_harvest()
	pose(0.0,"ready",0.0,1,0.0,false)

func _rad(angle: float) -> Vector3:
	return Vector3(sin(angle),0,cos(angle))

func _eye(body: Sculpt, light: Sculpt, at: Vector3, angle: float, jade: bool) -> void:
	var radius := Vector3(.137,.174,.067) if jade else Vector3(.207,.097,.079)
	var axis := Vector3(0,angle,0)
	var out := _rad(angle)
	body.ell(at,radius*1.36,DARK,axis,8)
	light.ell(at+out*.064,radius,LIME if jade else Color("ffcb46"),axis,8)
	body.ell(at+out*.136,Vector3(.034,radius.y*.88,.025),DARK,axis,6)
	light.ell(at+out*.16+Vector3.UP*.032,Vector3.ONE*.026,Color("ffffcf"),axis,5)

func _harvest() -> void:
	var mesh := Sculpt.new()
	# Willow legs bound to the old stake, with split-wood claws.
	for s: float in [-1.0,1.0]:
		var ankle := Vector3(.41*s,.20,.06)
		mesh.tube([ankle,Vector3(.57*s,.98,-.14),Vector3(.21*s,2.04,0)],[.14,.19,.24],BARK,7)
		mesh.tube([ankle,Vector3(.73*s,.16,.26),Vector3(1.08*s,.032,.52)],[.18,.11,.015],RUSH)
		for i in 3:
			var a := (i-1)*.53
			mesh.tube([ankle,ankle+_rad(a)*.27-Vector3.UP*.04,ankle+_rad(a)*.62-Vector3.UP*.18],[.13,.114,.017],STRAW if i==1 else BARK,5)
		for i in 4:
			var p := ankle+Vector3(.025*i*s,.07*i+.22,-.07-.02*i)
			mesh.tube([p,p+Vector3.UP*.045],[.19,.18],STRAW if i%2 else RUSH,8)
		_feet.append(_part(self,"Stilt"+str(_feet.size()),Vector3.ZERO,mesh))
	mesh.tube([Vector3(0,.63,-.28),Vector3(0,2.26,-.28)],[.11,.16],DARK)
	_part(self,"BoundRoots",Vector3.ZERO,mesh)
	# Ragged cape over a stalk body. Jagged hem catches light from each side.
	mesh.loft([[-.47,.78,.56,0,-.12],[.04,.39,.32,0,0],[.87,.84,.52,0,.04],[1.05,.52,.4,0,.04]],WINE)
	for i in 22:
		var n := _rad(TAU*i/22.0)
		var foot := n*(.76+.32*sin(i*1.7))+Vector3.DOWN*(.7+.48*absf(sin(i*2.2)))
		var base := n*.37
		mesh.tube([base,n*.58+Vector3.DOWN*.37,foot],[.17,.15,.022],RUSH if i%2 else STRAW,4)
		if i%2:
			var v := n.cross(Vector3.UP)*.21
			mesh.quad(base,n*.75+v-Vector3.UP*.48,n*1.02+Vector3.DOWN*(.56+.54*absf(sin(i))),n*.75-v-Vector3.UP*.41,SCARLET if i%3 else WINE)
	for i in 4:
		mesh.ell(Vector3(0,.05*i,0),Vector3(.49+.024*i,.09,.41+.021*i),STRAW if i%2 else BARK,Vector3(.02,0,.04),9)
	mesh.tube([Vector3(-1.72,.87,-.24),Vector3(1.72,.95,-.24)],[.092,.123],BARK,7)
	for i in range(-4,5):
		var end := Vector3(i*.38,.91+.009*i,-.24)
		mesh.tube([end,end+Vector3.RIGHT*.085],[.146,.146],STRAW,6)
	mesh.tube([Vector3(0,.99,.07),Vector3(0,.59,.61),Vector3(0,.26,.42)],[.19,.12,.007],STRAW,4)
	_spine = _part(self,"Crossbar",Vector3(0,1.81,0),mesh)
	# Charred stitched burlap mask, with amber embers in deep sockets.
	var fire := Sculpt.new()
	mesh.loft([[-.43,.23,.29,0,.14],[-.26,.52,.5,0,.1],[.23,.63,.61,0,0],[.48,.49,.48,0,0]],Color("bb7740"),10)
	for s: float in [-1.0,1.0]:
		var a := .91*s
		_eye(mesh,fire,_rad(a)*.568+Vector3(0,.075,.04),a,false)
		mesh.tube([Vector3(0,-.18,.596),Vector3(.37*s,-.21,.475),Vector3(.55*s,-.10,.174)],[.032,.03,.027],DARK,5)
		for i in 4:
			var p := _rad((.15+i*.29)*s)*.55+Vector3(0,-.26,.06)
			mesh.tube([p,p+Vector3(.01,.15,-.014)],[.027,.019],DARK,4)
		mesh.tube([Vector3(.13*s,.10,.65),Vector3(.46*s,.24,.37),Vector3(.67*s,.30,.03)],[.058,.074,.022],BARK)
	# Sloping, split-brim hat. Its tip curls away from the face.
	mesh.loft([[.36,1.07,.95,0,-.06],[.44,1.03,.96,0,-.05],[.53,.66,.6,0,-.06],[.84,.44,.39,.05,-.15],[1.15,.26,.25,.15,-.34],[1.36,.14,.15,.24,-.57],[1.38,.03,.04,.29,-.86]],Color("492337"),12)
	mesh.loft([[.48,.742,.68,0,-.054],[.6,.672,.62,.02,-.08]],SCARLET,12)
	for i in 6:
		mesh.tube([Vector3(.49,.6,-.17),Vector3(.68+.063*i,1.03+.05*sin(i),-.44+.11*i)],[.051,.01],STRAW if i%2 else RUSH,4)
	_head = _part(_spine,"HarrowMask",Vector3(0,1.4,.16),mesh)
	_part(_head,"Coals",Vector3.ZERO,fire,true)
	for s: float in [-1.0,1.0]:
		mesh.tube([Vector3.ZERO,Vector3(s*.39,-.17,.02),Vector3(s*.85,-.23,.10)],[.34,.31,.24],WINE,8)
		mesh.tube([Vector3(0,.17,.16),Vector3(s*.61,.033,.21),Vector3(.88*s,-.26,.22)],[.14,.114,.046],SCARLET)
		for j in 7:
			var n := Vector3(0,cos(j*.897),sin(j*.897))
			mesh.tube([Vector3(s*.73,-.18,.1)+n*.12,Vector3(s*(.98+.19*absf(cos(j))),-.27,.11)+n*.28],[.07,.014],STRAW if j%2 else RUSH,4)
		var arm := _part(_spine,"RagSleeve"+str(_arms.size()),Vector3(s*.57,.9,0),mesh)
		_arms.append(arm)
		mesh.tube([Vector3.ZERO,Vector3(s*.42,-.34,.12),Vector3(s*.51,-.94,.41),Vector3(s*.29,-1.18,.72),Vector3(s*.14,-1.02,1.04)],[.18,.142,.10,.065,.008],MOSS,7)
		for j in 3:
			mesh.tube([Vector3.ZERO,Vector3(s*.25,-.23,.25),Vector3(s*(.06+j*.16),-.62,.57),Vector3(s*(.01+j*.11),-.69,.8)],[.12,.11,.065,.005],BARK if j!=1 else RUSH,5)
		_tips.append(_part(arm,"BriarHook",Vector3(s*.85,-.23,.1),mesh))

func _fungus(mesh: Sculpt, at: Vector3, radius: float) -> void:
	mesh.tube([at,at+Vector3(.11,.75,-.18)*radius],[radius*.20,radius*.16],SAGE,5)
	var top := at + Vector3(.11,.76,-.18)*radius
	mesh.ell(top,Vector3(1,.22,1)*radius,LIME,Vector3.ZERO,7)
	mesh.tube([top,top+Vector3.UP*radius*.38,top+Vector3.UP*radius*.63],[radius*1.04,radius*.74,radius*.32],VIOLET,8)
	mesh.ell(top+Vector3(-.21,.56,.1)*radius,Vector3(.28,.129,.28)*radius,LILAC,Vector3.ZERO,5)

func _blight() -> void:
	var mesh := Sculpt.new()
	# Several ring roots converge at the suspended dryad's waist.
	for side in 2:
		for j in 6:
			var i := j*2+side
			var n := _rad(TAU*i/12.0)
			var tangent := n.cross(Vector3.UP)
			mesh.tube([n*.22+Vector3.UP*2.33,n*.52+tangent*.28+Vector3.UP*1.62,n*.67-tangent*.14+Vector3.UP*.75,n*1.06+Vector3.UP*.25,n*(1.27+.15*cos(i))+.05*Vector3.UP],[.29,.23,.17,.12,.02],MOSS if i%2 else PLUM,7)
			if i%2:
				_fungus(mesh,n*1.08+Vector3.UP*.15,.17+.053*sin(i))
		_feet.append(_part(self,"Mycelium"+str(side),Vector3.ZERO,mesh))
	mesh.loft([[-.75,.51,.49,0,0],[.18,.41,.41,0,0],[.65,.98,.66,0,0],[.91,.61,.55,0,0]],MOSS)
	for i in 10:
		var n := _rad(TAU*i/10.0)
		mesh.tube([n*.78+Vector3.UP*.66,n*.45+Vector3.UP*.15,n*.57-Vector3.UP*.51,n*.75-Vector3.UP*(.8+.26*sin(i))],[.16,.11,.13,.005],SAGE if i%2 else MOSS,5)
	for s: float in [-1.0,1.0]:
		mesh.ell(Vector3(s*.40,.5,.29),Vector3(.22,.34,.24),LIME,Vector3(0,0,-.23*s),6)
		for i in 3:
			_fungus(mesh,Vector3(s*(.72+.23*i),.38-i*.26,-.1),.31-.044*i)
	_spine = _part(self,"VerdantChest",Vector3(0,2.14,0),mesh)
	# Pale face with three sickly lantern eyes and suspended spore filaments.
	mesh.loft([[-.43,.20,.25,0,.12],[-.24,.49,.4,0,.055],[.27,.56,.5,0,0],[.57,.72,.64,0,0]],Color("ceaa91"),9)
	var light := Sculpt.new()
	for i in range(-1,2):
		var a := i*1.12
		var at := _rad(a)*.49+Vector3(0,.02,.02)
		_eye(mesh,light,at,a,true)
		mesh.tube([at,at-Vector3.UP*.25,at-Vector3.UP*(.57+.15*i)],[.054,.04,.005],SAGE,4)
	# Broad bruised cap, luminous radiating gills, and irregular fruiting buds.
	mesh.loft([[.37,.56,.52,0,0],[.56,1.35,1.21,0,-.10],[.74,1.61,1.52,0,-.14]],SAGE,20)
	mesh.loft([[.69,1.71,1.62,0,-.14],[.81,1.64,1.55,0,-.14],[1.20,1.20,1.09,.04,-.12],[1.45,.68,.67,-.04,-.1],[1.53,.33,.32,-.14,-.13]],VIOLET,18)
	for j in 24:
		var n := _rad(TAU*j/24.0)
		var brim := n*1.52+Vector3(0,.675,-.12)
		mesh.tube([n*.5+Vector3.UP*.34,brim],[.054,.086],LIME if j%2 else MOSS,4)
		if j%3 == 0:
			var p := brim - n*.19 - Vector3.UP*(.85+.22*sin(j))
			mesh.tube([brim,p],[.041,.021],MOSS,4)
			light.ell(p,Vector3(.055,.096,.055),LIME,Vector3.ZERO,5)
		var r := .61+.68*absf(sin(j*1.85))
		var p := n*r+Vector3(0,1.745-.49*r,-.12)
		mesh.ell(p,Vector3(.09+.055*sin(j),.058,.13),LIME if j%4==0 else LILAC,Vector3(.5*cos(TAU*j/24.0),0,-.5*sin(TAU*j/24.0)),5)
	for i in 3:
		_fungus(mesh,Vector3(.34*i-.48,1.40,-.23),.24-.04*i)
	_head = _part(_spine,"FruitingVeil",Vector3(0,1.01,.13),mesh)
	_part(_head,"SporeLight",Vector3.ZERO,light,true)
	for s: float in [-1.0,1.0]:
		mesh.tube([Vector3.ZERO,Vector3(.5*s,.19,-.06),Vector3(.85*s,-.15,.13)],[.232,.187,.14],MOSS,6)
		for j in 3:
			mesh.tube([Vector3(.31*s,.1,0),Vector3(.85*s,.35-j*.12,-.45),Vector3((1.03+j*.22)*s,.65-j*.15,-.72),Vector3((1.24+j*.16)*s,1.07-j*.26,-.93)],[.081,.075,.057,.009],SAGE,5)
		var arm := _part(_spine,"SporeLimb"+str(_arms.size()),Vector3(.65*s,.6,0),mesh)
		_arms.append(arm)
		var palm := Vector3(.42*s,-.14,.73)
		mesh.tube([Vector3.ZERO,Vector3(.22*s,-.41,.41),palm],[.16,.137,.095],BARK,7)
		_fungus(mesh,palm,.38)
		for j in 4:
			var offset := _rad(TAU*j/4.0)
			mesh.tube([palm,palm+offset*.38+Vector3.UP*.14,palm+offset*.51+Vector3.UP*.44],[.076,.055,.007],SAGE,4)
		_tips.append(_part(arm,"Bloom",Vector3(.85*s,-.15,.13),mesh))

func pose(time: float, state: String, phase: float, stage: int, hit: float, reduced: bool) -> void:
	if not is_instance_valid(_spine):
		return
	var beat := 0.0 if reduced else sin(time*(2.1+stage*.17))
	var t := clampf(phase,0.0,1.0)
	var wind := smoothstep(0.0,.93,t) if state=="tell" else 1.0-smoothstep(0.0,.52,t) if state=="strike" else 0.0
	var lash := smoothstep(0.0,.52,t) if state=="strike" else 1.0-smoothstep(0.0,.68,t) if state=="rest" else 0.0
	var wilt := t if state=="death" else .42 if state=="stunned" else 0.0
	var flare := sin(t*PI) if state=="shift" else 0.0
	var amount := .56 if reduced else 1.0
	var stride := sin(TAU*t)*amount if state=="close" else 0.0
	var step_lift := (1.0-cos(TAU*t))*amount if state=="close" else 0.0
	_spine.rotation.x = amount*(-.22*wind+.34*lash-.14*hit)+.31*wilt
	_spine.rotation.z = beat*.039+(.08*wind-.1*lash)*amount+stride*.058
	_spine.position.y = (2.14 if _dryad else 1.81)+(.064 if _dryad else .035)*beat+.07*flare+.045*step_lift
	_head.rotation = Vector3(-.14+.07*beat-.22*wind+.22*wilt,.09*beat,.09*(wind-lash))
	for i in _arms.size():
		var s := -1.0 if i==0 else 1.0
		var sweep := 1.0 if _dryad or i==0 else .58
		# Stagger the tendrils in two groups. The height bias and reverse swing
		# on the arms give the scarecrow its asymmetrical bird-like gait.
		var lift := maxf(0.0,s*stride)
		_feet[i].position = Vector3(0,lift*(.10 if _dryad else .17),s*stride*(.19 if _dryad else .37))
		_feet[i].rotation.y = s*stride*.16 if _dryad else 0.0
		_feet[i].scale.y = 1.0-.07*lift
		_arms[i].rotation.z = s*(beat*.032+.50*wind+.23*flare-.42*wilt)
		_arms[i].rotation.y = s*(.14*wind-.95*lash*sweep-.13)+stride*.19
		_tips[i].rotation.x = (.24*wind+.88*lash-.23*wilt+.08*beat)*(1.0 if _dryad else -1.0)
		_tips[i].rotation.y = s*(.12*beat-.28*lash)
	var luminance := 1.0+(.45*wind+.6*flare)*amount
	_light.albedo_color = Color(luminance,luminance,luminance,1)
