extends RefCounted
const Armor = preload("res://pilgrimage3d/hero_armor.gd")
const G = preload("res://pilgrimage3d/hero_mesh.gd")

# The straps, guards and shoes stay on the existing action sockets. A
# continuous sleeve and trouser leg run under them across each joint.
static func bind(actor: Node3D) -> void:
	var body := preload("res://pilgrimage3d/hero_skin.gd").new()
	body.name = "Anatomy"
	actor._body.add_child(body)
	body.fit(actor)
	if actor._geo.sleepwear:
		# Mask only the gear meshes. Hiding a socket would hide its children.
		for group in [actor._shoulders,actor._elbows,actor._thighs,actor._knees]:
			for gear: MeshInstance3D in group:
				gear.layers = 0
				gear.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _band(g: G, y: float, r: float, h: float, color: Color, n: int, ratio: float = 1.0) -> void:
	g.loft([[y,r,r*ratio,0,0],[y+h,r,r*ratio,0,0]],color,n,false)

static func upper_arm(g: G, look: Dictionary, detailed: bool, side: float, kit: String="") -> void:
	if not kit.is_empty() and not g.sleepwear:
		Armor.shoulder(g,kit,detailed,side)
		return
	g.finish_type = G.WOOL
	var n := 15 if detailed else 7
	var velvet := g.base.darkened(0.17)
	var warden: bool = look.outfit==2
	# A recessed lining peeks out from under the shaped shoulder guard.
	g.loft([[-0.119,0.082,0.093,0.009*side,0],[-0.091,0.092,0.105,0.009*side,0]],velvet,n,false)
	var tint := g.metal if warden or (side > 0 and look.outfit==0) else g.trim if look.outfit==1 else g.base
	var radius := 0.108 if warden else 0.094
	var armor: bool = warden or (side>0 and look.outfit==0)
	g.finish_type = G.IRON if armor else (G.HIDE if look.outfit==1 else G.WOOL)
	g.loft([[-0.101,radius*0.89,radius,0.012*side,0],[-0.072,radius,radius*1.13,0.016*side,0],[0.003,radius,radius*1.17,0.011*side,0],[0.051,radius*0.8,radius*0.96,0,0],[0.073,radius*0.35,radius*0.48,-0.018*side,0],[0.078,0.013,0.021,-0.022*side,0]],tint,n)
	g.loft([[-0.108,radius*0.91,radius*1.06,0.012*side,0],[-0.091,radius*0.98,radius*1.11,0.012*side,0]],g.gold,n,false)
	# The lower lame overlaps the shoulder guard.
	if armor:
		var r := radius*0.84
		g.loft([[-0.152,r*0.89,r,0.017*side,0],[-0.146,r*1.03,r*1.15,0.013*side,0],[-0.104,r*0.99,r*1.14,0.018*side,0],[-0.081,r*0.91,r*1.07,0.012*side,0]],g.metal.darkened(0.31),n,false)
		g.loft([[-0.152,r*0.92,r*1.06,0.016*side,0],[-0.142,r*1.065,r*1.17,0.013*side,0]],g.metal.lightened(0.2),n,false)
		# The crest points down the arm. Its ridge stays visible
		# even when the hand carrying the weapon is in front of the chest.
		var pts: Array[Vector3] = [
			Vector3((0.017+radius*0.97)*side,-0.088,0.0),
			Vector3((0.015+radius*0.880)*side,-0.037,radius*0.68),
			Vector3((0.016+radius*1.01)*side,0.002,0.0),
			Vector3((0.015+radius*0.880)*side,-0.037,-radius*0.68)]
		var apex := Vector3((0.019+radius*1.10)*side,-0.034,0)
		for i in 4:
			var a := pts[i]
			var b := pts[(i+1)%4]
			var u := a.lerp(apex,0.14)
			var v := b.lerp(apex,0.14)
			g.quad(a,b,v,u,g.gold)
			g.tri(u,v,apex,g.metal.lightened(0.18) if i in [1,2] else g.metal.darkened(0.39))
		g.tube([pts[0],apex,pts[2]],[0.001,0.0045,0.001],g.gold,4)
		for z: float in [-1,1]:
			g.tube([Vector3(0,0.074,radius*0.07*z),Vector3(radius*0.60*side,0.066,radius*0.27*z),Vector3(radius*0.95*side,0.022,radius*0.58*z)],[0.001,0.005,0.001],g.gold,4)
	else:
		# The unarmoured sleeve carries the same diamond in woven braid.
		var seam_x := side*(radius+0.016)
		var middle := Vector3(seam_x,-0.040,0)
		var top := middle+Vector3.UP*0.042
		var bottom := middle+Vector3.DOWN*0.043
		for z: float in [-1,1]:
			var tip := middle+Vector3(-side*0.008,0,z*0.051)
			g.quad(top,tip,bottom,middle+Vector3(side*0.006,0,0),g.base.darkened(0.28))
			g.tube([top,tip,bottom],[0.002,0.005,0.002],g.gold,4)
	if not detailed:
		return
	if armor:
		# Gilded chevrons with a hammered edge. Follow the dome rather than
		# placing flat badges in front of it.
		for layer in 2:
			var ridge: Array[Vector3] = []
			for i in 13:
				var t := (i-6)/6.0
				var a := t*1.21
				var lean := absf(t)
				var y := -0.068+0.059*lean+layer*0.017
				ridge.append(Vector3((0.016+radius*1.023*sin(a))*side,y,radius*1.18*cos(a)))
			g.tube(ridge,[0.005 if layer==0 else 0.002],g.gold if layer==0 else g.metal.darkened(0.41),5)
		g.ell(Vector3(0.016*side,-0.019,radius*1.176), Vector3(0.014,0.022,0.003),g.metal.darkened(0.43),Vector3.ZERO,6)
		g.ell(Vector3(0.016*side,-0.019,radius*1.20), Vector3(0.010,0.017,0.004),g.gold,Vector3.ZERO,6)
	else:
		for j in 2:
			var seam: Array[Vector3] = []
			for i in 9:
				var a := (i-4)*0.27
				seam.append(Vector3((0.012+radius*0.995*sin(a))*side,-0.089+0.01*j,radius*1.122*cos(a)))
			g.tube(seam,[0.0026],g.trim.darkened(0.53) if j==0 else g.gold.darkened(0.16),4)
	for z: float in [-0.057,0.0,0.057]:
		g.ell(Vector3((radius+0.012-absf(z)*0.23)*side,-0.062,z),Vector3(0.009,0.009,0.009),g.gold,Vector3.ZERO,6)
	g.finish_type = G.HIDE
	_band(g,-0.258,0.069,0.023,g.trim,12,1.13)
	_band(g,-0.237,0.069,0.005,g.gold.darkened(0.24),12,1.13)

static func forearm(g: G, look: Dictionary, detailed: bool, side: float) -> void:
	var n := 14 if detailed else 7
	var cuff := g.metal.darkened(0.22) if look.outfit==2 else g.trim
	g.finish_type = G.IRON if look.outfit==2 else G.HIDE
	g.loft([[-0.252,0.046,0.049,0,0],[-0.217,0.049,0.054,0,0],[-0.088,0.068,0.074,0,0],[-0.063,0.069,0.076,0,0]],cuff,n,false)
	var upper := Vector3(0.071*side,-0.078,0)
	var lower := Vector3(0.049*side,-0.229,0)
	var crest := Vector3(0.071*side,-0.131,0)
	for z: float in [-1,1]:
		var wing := Vector3(0.056*side,-0.108,z*0.047)
		g.tri(upper,wing,crest,cuff.lightened(0.22))
		g.tri(crest,wing,lower,cuff.darkened(0.14))
		g.tube([upper,wing,lower],[0.002,0.0035,0.001],g.gold,4)
	_band(g,-0.249,0.048,0.017,g.gold,n,1.1)
	if detailed:
		_band(g,-0.089,0.072,0.025,g.trim.darkened(0.41),n,1.08)
		_band(g,-0.184,0.059,0.019,g.trim.darkened(0.34),n,1.06)
		g.tube([Vector3(0.074*side,-0.07,0),Vector3(0.057*side,-0.19,0),Vector3(0.049*side,-0.238,0)],[0.006,0.004,0.004],g.gold,5)

static func thigh(g: G, _look: Dictionary, detailed: bool, side: float) -> void:
	g.finish_type = G.HIDE
	var n := 14 if detailed else 7
	if detailed:
		for y: float in [-0.308,-0.278]:
			_band(g,y,0.083,0.016,g.trim,n,1.13)
		g.ell(Vector3(0.081*side,-0.288,0.012),Vector3(0.009,0.031,0.024),g.gold.darkened(0.21),Vector3.ZERO,8)
	else:
		_band(g,-0.305,0.084,0.03,g.trim,n,1.13)

static func shin(g: G, look: Dictionary, detailed: bool, _side: float) -> void:
	var n := 14 if detailed else 7
	var brown := g.trim.darkened(0.21)
	var armour := g.metal.darkened(0.22) if look.outfit==2 else brown
	g.finish_type = G.HIDE
	_band(g,-0.135,0.084,0.064,brown.darkened(0.27),n,1.10)
	_band(g,-0.09,0.087,0.017,g.gold,n,1.10)
	if detailed:
		for y: float in [-0.358,-0.325]:
			_band(g,y,0.063,0.022,brown.darkened(0.39),n,1.18)
		_band(g,-0.015,0.076,0.029,brown.darkened(0.34),n,1.07)
	# Angular fitted poleyn and leather trim with a raised central keel.
	g.finish_type = G.IRON if look.outfit==2 else G.HIDE
	var rim: Array[Vector3] = [
		Vector3(0,0.081,0.079),Vector3(-0.055,0.053,0.063),
		Vector3(-0.071,0.012,0.042), Vector3(-0.056,-0.041,0.069),
		Vector3(0,-0.093,0.092),Vector3(0.056,-0.041,0.069),
		Vector3(0.071,0.012,0.042),Vector3(0.055,0.053,0.063)]
	var peak := Vector3(0,0.006,0.111)
	for i in 8:
		var a := rim[i]
		var b := rim[(i+1)%8]
		var inner_a := a.lerp(peak,0.138)
		var inner_b := b.lerp(peak,0.138)
		g.tri(inner_a,inner_b,peak,armour.lightened(0.13) if i<4 else armour)
		g.quad(a,b,inner_b,inner_a,g.gold)
	g.tube([rim[0],peak,rim[4]],[0.0025,0.004,0.0025],g.gold,4)
	if detailed:
		for sign_x: float in [-1.0,1.0]:
			g.ell(Vector3(sign_x*0.050,0.012,0.068),Vector3(0.007,0.007,0.007),g.gold,Vector3.ZERO,6)
		g.tube([Vector3(0,-0.113,0.084),Vector3(0,-0.264,0.07),Vector3(0,-0.31,0.066)],[0.005,0.004,0.003],g.gold.darkened(0.31))

static func foot(g: G, look: Dictionary, detailed: bool, _side: float) -> void:
	g.finish_type = G.HIDE
	var n := 16 if detailed else 8
	if g.sleepwear:
		g.finish_type = G.WOOL
		g.loft([[-0.11,0.05,0.117,0,0.048],[-0.093,0.064,0.128,0,0.054],
			[-0.063,0.064,0.129,0,0.056],[-0.04,0.058,0.106,0,0.031],
			[-0.014,0.054,0.067,0,0.004],[0.051,0.057,0.067,0,0]],g.base.darkened(0.26),n)
		_band(g,0.038,0.059,0.016,g.base.darkened(0.32),n,1.18)
		return
	var shade := g.trim.darkened(0.43)
	g.loft([[-0.111,0.076,0.151,0,0.063],[-0.084,0.078,0.154,0,0.062]],Color("221923"),n)
	g.loft([[-0.086,0.075,0.151,0,0.063],[-0.05,0.077,0.144,0,0.057],[-0.031,0.072,0.142,0,0.054],[-0.009,0.07,0.102,0,0.023],[0.048,0.062,0.072,0,0]],shade,n)
	if detailed:
		var toe := g.metal.darkened(0.31) if look.outfit==2 else g.trim.darkened(0.25)
		g.finish_type = G.IRON if look.outfit==2 else G.HIDE
		g.loft([[-0.088,0.072,0.068,0,0.148],[-0.057,0.072,0.063,0,0.149],[-0.034,0.065,0.059,0,0.145],[-0.017,0.047,0.048,0,0.128],[-0.013,0.018,0.032,0,0.12]],toe,14)
		for i in 3:
			var p := Vector3(0,0.058-i*0.021,0.079+i*0.031)
			g.tube([p+Vector3(-0.052,-0.013,0),p,p+Vector3(0.052,-0.013,0)],[0.004,0.004,0.004],g.gold.darkened(0.36),5)
	else:
		g.tube([Vector3(-0.064,-0.019,0.103),Vector3(0,0.013,0.112),Vector3(0.064,-0.019,0.103)],[0.002,0.006,0.002],g.gold,4)
