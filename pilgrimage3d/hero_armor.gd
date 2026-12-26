extends RefCounted
## Worn over the player's tunic. All fittings share the existing joint mesh,
## material and weather pass. The same cut follows each body width.
const G = preload("res://pilgrimage3d/hero_mesh.gd")
const LEATHER := Color("85452c")
const WELT := Color("50281b")
const STEEL := Color("627d93")
const SILVER := Color("b9d2e2")
const VELVET := Color("553970")
const CRYSTAL := Color("58e4d9")

# Build the shell on the wardrobe's actual cross sections. The first ring
# tucks behind the waist belt, and the last folds under the scarf.
static func torso(g:G, kind:String, detailed:bool, point:Callable) -> void:
	var rows: Array = []
	var n := 24 if detailed else 12
	for y: float in [1.009,1.045,1.095,1.21,1.30,1.36,1.406,1.438]:
		var lip := 0.011 if y<1.40 else 0.006
		var x:Vector3 = point.call(PI/2,y,lip)
		var z:Vector3 = point.call(0.0,y,lip)
		rows.append([y,x.x,z.z,0,0])
	match kind:
		"hide_coat":
			g.finish_type = G.HIDE
			g.loft(rows,LEATHER,n,false)
			# Rolled lapels, dark saddle seams and brass toggle closures.
			for side:float in [-1,1]:
				_band(g,point,side,[[0.11,1.021],[0.12,1.095],[0.11,1.21],
					[0.16,1.30],[0.51,1.36],[0.69,1.408]],0.09,WELT,Color("de9655"))
				if detailed:
					# Saddle stitches run just inside each turned edge.
					for i in 14:
						var y := 1.043+i*0.018
						var a := side*(0.166+smoothstep(1.21,1.30,y)*0.05)
						g.tube([point.call(a,y,0.021),point.call(a,y+0.009,0.021)],
							[0.0013],Color("efc68e"),3)
					_band(g,point,side,[[0.82,1.022],[0.83,1.095],[0.85,1.21],
						[1.02,1.30],[1.07,1.36]],0.028,WELT,LEATHER.lightened(0.2))
			for y:float in [1.075,1.175,1.275]:
				var center:Vector3 = point.call(0.,y,0.023)
				g.tube([center-Vector3.RIGHT*0.057,center+Vector3.RIGHT*0.057],[0.011],WELT,5)
				g.tube([center+Vector3(-0.019,0,0.01),center+Vector3(0.019,0,0.01)],[0.006],g.gold,6)
				if detailed:
					for side:float in [-1,1]:
						g.ell(center+Vector3(side*0.047,0,0.01),Vector3(0.006,0.006,0.005),g.gold,Vector3.ZERO,5)
		"chain_mail":
			g.finish_type = G.MAIL
			g.loft(rows,STEEL,n,false)
			# A pair of dark load straps bear the weight of the pauldrons.
			g.finish_type = G.HIDE
			for side:float in [-1,1]:
				_band(g,point,side,[[0.52,1.021],[0.53,1.095],[0.60,1.21],
					[0.70,1.30],[0.74,1.36],[0.82,1.406]],0.105,WELT,Color("ca9e67"))
				for y:float in [1.08,1.23,1.31]:
					var at:Vector3 = point.call(side*(0.54 if y<1.1 else 0.69),y,0.023)
					g.ell(at,Vector3.ONE*0.008,g.gold,Vector3.ZERO,6 if detailed else 5)
			# The gorget drops to a point between the load straps.
			g.finish_type = G.IRON
			for side:float in [-1,1]:
				_band(g,point,side,[[0.0,1.242],[0.14,1.258],[0.30,1.28],
					[0.49,1.318],[0.63,1.36],[0.76,1.406]],0.072,STEEL.darkened(0.38),SILVER)
			_badge(g,Vector3(0,1.247,0.182),Vector3.BACK,Vector3.RIGHT,0.031,g.gold)
			g.loft([[1.022,0.175,0.14,0,0],[1.034,0.18,0.144,0,0],
				[1.073,0.185,0.145,0,0],[1.082,0.181,0.139,0,0]],STEEL.darkened(0.22),n,false)
			g.loft([[1.067,0.186,0.146,0,0],[1.074,0.186,0.146,0,0]],SILVER,n,false)
		"veil_cloak":
			g.finish_type = G.WOOL
			g.loft(rows,VELVET,n,false)
			# Inlaid crystal and silver ribbons rise along the folded front.
			for side: float in [-1,1]:
				_band(g,point,side,[[0.14,1.018],[0.36,1.095],[0.71,1.21],
					[0.92,1.30],[1.0,1.36],[1.04,1.404]],0.155,Color("32224c"),SILVER)
				_band(g,point,side,[[0.0,1.12],[0.26,1.21],[0.47,1.30],
					[0.65,1.36],[0.78,1.406]],0.052,Color("39748b"),CRYSTAL)
			_badge(g,Vector3(0,1.229,0.17),Vector3.BACK,Vector3.RIGHT,0.044,CRYSTAL)
			if detailed:
				# Fine spangles taper away from the center stone.
				for side:float in [-1,1]:
					for i in 5:
						var at:Vector3 = point.call(side*(0.57+i*0.105),1.152+i*0.036,0.023)
						var dy := Vector3.UP*(0.006+0.005*sin(PI*i*0.25))
						var dx := Vector3(0.0035,0,-side*0.002)
						g.quad(at+dx,at+dy,at-dx,at-dy,CRYSTAL)

# Inset strips bend with the chest rather than bridging across its curvature.
static func _band(g:G,point:Callable,side:float,path:Array,width:float,tint:Color,edge:Color)->void:
	var inside: Array = []
	var outside: Array = []
	for p:Array in path:
		inside.append(point.call((p[0]-width)*side,p[1],0.019))
		outside.append(point.call((p[0]+width)*side,p[1],0.019))
	for i in inside.size()-1:
		if side>0:
			g.quad(inside[i],outside[i],outside[i+1],inside[i+1],tint)
		else:
			g.quad(outside[i],inside[i],inside[i+1],outside[i+1],tint)
	g.tube(outside,[0.0035],edge,4)

static func _badge(g:G,center:Vector3,normal:Vector3,across:Vector3,size:float,stone:Color)->void:
	g.finish_type = G.GLASS
	var tip := center+normal*size*0.40
	var x := across*size*0.63
	var y := Vector3.UP*size*1.38
	var corners := [center+x,center+y,center-x,center-y,center+x]
	for i in 4:
		g.tri(corners[i],corners[i+1],tip,stone.lightened(0.32) if i<2 else stone.darkened(0.32))
	g.finish_type = G.HONED
	g.tube(corners,[0.004],SILVER,5)

static func shoulder(g:G,kind:String,detailed:bool,side:float)->void:
	var n := 16 if detailed else 8
	var mail := kind=="chain_mail"
	var veil := kind=="veil_cloak"
	var shell := STEEL if mail else VELVET if veil else LEATHER
	var trim := SILVER if mail or veil else Color("dfac6b")
	var radius := 0.114 if mail else 0.105 if veil else 0.100
	# A bell-shaped cap floats over the sleeve. The binding and lower
	# overlapping lame travel with the upper arm during a full sword arc.
	g.finish_type = G.MAIL if mail else G.WOOL if veil else G.HIDE
	g.loft([[-0.153,0.079,0.090,side*0.015,0],[-0.142,0.092,0.106,side*0.015,0],
		[-0.102,0.094,0.106,side*0.015,0],[-0.071,0.083,0.099,side*0.01,0]],shell.darkened(0.25),n,false)
	g.finish_type = G.IRON if mail else G.WOOL if veil else G.HIDE
	g.loft([[-0.102,radius*0.92,radius*1.11,0.015*side,0],[-0.080,radius,radius*1.17,0.016*side,0],
		[0.008,radius,radius*1.18,0.011*side,0],[0.054,radius*0.79,radius*0.96,0,0],
		[0.077,radius*0.39,radius*0.5,-0.016*side,0],[0.082,0.013,0.021,-0.024*side,0]],shell,n)
	g.finish_type = G.HONED if mail or veil else G.HIDE
	g.loft([[-0.108,radius*0.93,radius*1.13,0.015*side,0],[-0.099,radius*0.98,radius*1.16,0.015*side,0],
		[-0.089,radius*1.01,radius*1.18,0.016*side,0]],trim,n,false)
	if veil:
		_badge(g,Vector3(side*0.122,-0.032,0),Vector3.RIGHT*side,Vector3.FORWARD*side,0.037,CRYSTAL)
		for z:float in [-1,1]:
			# Follow the cap along the 45-degree meridian on both LODs.
			var piping:Array = []
			for row:Array in [[0.082,0.013,0.021,-0.024],[0.077,radius*0.39,radius*0.5,-0.016],
					[0.054,radius*0.79,radius*0.96,0],[0.008,radius,radius*1.18,0.011],
					[-0.080,radius,radius*1.17,0.016],[-0.092,radius*1.01,radius*1.18,0.016]]:
				piping.append(Vector3(side*(row[3]+row[1]*0.723),row[0],z*row[2]*0.723))
			g.tube(piping,[0.003],CRYSTAL,4)
	elif mail:
		g.loft([[-0.054,radius*1.04,radius*1.21,0.017*side,0],[-0.044,radius*1.06,radius*1.23,0.017*side,0],
			[0.02,radius*0.99,radius*1.19,0.012*side,0],[0.059,radius*0.82,radius*0.98,0,0],
			[0.086,0.038,0.057,-0.016*side,0]],STEEL.lightened(0.18),n)
		g.loft([[-0.059,radius*1.05,radius*1.22,0.017*side,0],[-0.047,radius*1.065,radius*1.24,0.017*side,0]],SILVER,n,false)
	else:
		g.loft([[-0.071,0.102,0.120,0.016*side,0],[-0.043,0.103,0.122,0.016*side,0]],WELT,n,false)
	if detailed and not veil:
		for angle:float in [-1.25,-0.65,0,0.65,1.25]:
			var x := (0.017+radius*cos(angle)*(1.06 if mail else 1.03))*side
			var z := radius*sin(angle)*(1.23 if mail else 1.21)
			g.ell(Vector3(x,-0.03 if mail else -0.057,z),Vector3.ONE*0.006,g.gold,Vector3.ZERO,5)
