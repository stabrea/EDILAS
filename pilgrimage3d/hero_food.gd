extends Node3D
## Served food is visual only. Nutrition owns inventory, effects and the bite clock.
const Hands = preload("res://pilgrimage3d/hero_hands.gd")
const Apple = preload("res://pilgrimage3d/bitten_apple.gd")
const Meals = preload("res://pilgrimage3d/kitchen_dishes.gd")
const Geometry = preload("res://pilgrimage3d/hero_mesh.gd")
const BERRY := Color("d62849")
const HONEY := Color("f7b54b")
const FLESH := Color("bd5230")
const LEAF := Color("8fbb48")
const CRUST := Color("8c3a20")
const WOOD := Color("9b643b")
const PALE := Color("ffe3a1")
const GRIP := Hands.GRIP
enum Style { SOUP, PLATE, HANDFUL, STICK, DRINK }

var style := Style.SOUP
var item := ""
var dish: MeshInstance3D
var utensil: MeshInstance3D
var _loaded: ArrayMesh
var _empty: ArrayMesh
var _ripe: MeshInstance3D
var _hands: Array[Node3D]=[]
static var _cluster: ArrayMesh
static var _fruit: ArrayMesh
const PICK := Vector3(-.044,.014,-.012)
const MIX_PICK := Vector3(-.017,.016,.008)
const BUNCH_OFFSET := Vector3(.006,.062,.009)
const PLUCK := .235
const SWALLOW := .544
const FIRST := .36
const SECOND := .68

# Each hand keeps one surface. Normalized keys interpolate from the resting
# fingers to a rim support, handle, fruit cradle or two-fingertip pinch.
func fingers(hands: Array[Node3D],t: float) -> void:
	var right := Vector4.ZERO
	var left := Vector4.ZERO
	if visible:
		_hands=hands
		var close := smoothstep(.015,.145,t)-smoothstep(.87,1.,t)
		match style:
			Style.HANDFUL:
				if item=="apple":
					var curl := smoothstep(.06,.185,t)-smoothstep(.855,.975,t)
					left=Vector4(0.,1.-curl,curl,0.)
					right.x=close
				else:
					var find := smoothstep(.045,.145,t)-smoothstep(.67,.825,t)
					var pinch := smoothstep(.15,PLUCK,t)-smoothstep(SWALLOW,.626,t)
					right=Vector4(1.-find,find-pinch,pinch,0.)
					left.w=close
			Style.PLATE,Style.SOUP:
				right.w=close
				left.x=close
			Style.STICK,Style.DRINK:
				right.x=.38*(1.-close)
	for i in 2:
		var palm:=hands[i] as MeshInstance3D
		var weights:=right if i==0 else left
		for k in mini(4,palm.get_blend_shape_count()):
			if palm.get_blend_shape_value(k)!=weights[k]:
				palm.set_blend_shape_value(k,weights[k])

func jaw(t: float) -> float:
	if not visible:return 0.
	if style==Style.DRINK:return .34*_lift(t)
	var end:=SWALLOW if style==Style.HANDFUL else .59
	var open:=0.
	if item=="apple":
		end=SECOND
		open=smoothstep(.21,.29,t)-smoothstep(.331,FIRST,t)
		open+=.29*sin(PI*smoothstep(.377,.49,t))
	open+=smoothstep(end-.165,end-.07,t)-smoothstep(end-.025,end+.034,t)
	var chew:=sin((t-end)*PI*10.)
	return open+.29*chew*chew*smoothstep(end+.03,end+.075,t)*(1.-smoothstep(.84,.98,t))

static func serving(id: String) -> Style:
	match id:
		"apple","berry","trail_mix": return Style.HANDFUL
		"skewer","camp_fish","fire_ribs": return Style.STICK
		"ale","tonic","ember_cordial": return Style.DRINK
		"omelet","fish_pie","feast","root_glaze","fern_roll","dune_cake","dusk_fillet","sunrise_roast":
			return Style.PLATE
		_: return Style.SOUP

func prepare(g: Geometry, id: String) -> void:
	# Swap meshes only when the meal changes. Keep no inventory-sized cache.
	var next := id.get_slice("@",0)
	if serving(next)==Style.SOUP and next!="tide_chowder":
		next = "stew"
	if item==next:
		return
	item = next
	style = serving(item)
	if not dish:
		dish = MeshInstance3D.new()
		dish.name = "Serving"
		add_child(dish)
		utensil = MeshInstance3D.new()
		utensil.name = "Utensil"
		add_child(utensil)
	if _ripe:_ripe.hide()
	utensil.visible = style in [Style.SOUP,Style.PLATE]
	utensil.mesh = null
	_loaded = null
	_empty = null
	if utensil.visible:
		# The exact helping from the stove stays recognizable on the road.
		dish.mesh = Meals.make(item)
		_empty = _cutlery(g,false)
		_loaded = _cutlery(g,true)
		utensil.mesh = _loaded
		return
	dish.basis = Basis.IDENTITY
	if item in ["berry","trail_mix"]:
		_bunch()
		if item=="trail_mix":
			_berries(g)
			dish.mesh=g.finish()
			_ripe.position=MIX_PICK
		return
	match style:
		Style.HANDFUL:
			dish.mesh=Apple.mesh()
			return
		Style.STICK: _skewer(g)
		Style.DRINK: _drink(g)
	dish.mesh = g.finish()

func _cutlery(g: Geometry, loaded: bool) -> ArrayMesh:
	g.tube([Vector3(0,0,.038),Vector3(0,0,.006),Vector3(0,0,-.072)],[.009,.012,.007],WOOD,7)
	g.tube([Vector3(0,0,-.061),Vector3(0,0,-.073)],[.009,.009],g.gold,7)
	g.tube([Vector3(0,0,-.073),Vector3(0,0,-.112)],[.007,.005],g.metal,6)
	if style==Style.PLATE:
		for offset: float in [-.01,0,.01]:
			g.tube([Vector3(0,0,-.10),Vector3(offset,-.003,-.113),Vector3(offset,.003,-.155)],[.004,.003,.001],g.metal,4)
		if loaded:
			g.ell(Vector3(0,.003,-.132),Vector3(.022,.016,.022),_dish_tint(),Vector3(0,.16,0),7)
	else:
		g.ell(Vector3(0,0,-.135),Vector3(.023,.007,.032),g.metal,Vector3.ZERO,8)
		if loaded:
			g.ell(Vector3(0,.007,-.135),Vector3(.021,.007,.029),_dish_tint(),Vector3.ZERO,7)
			g.ell(Vector3(-.004,.013,-.136),Vector3(.011,.006,.01),HONEY,Vector3.ZERO,6)
	if loaded:
		g.ell(Vector3(.005,.016,-.129),Vector3(.011,.004,.005),LEAF if item!="dune_cake" else BERRY,Vector3(.5,.7,0),6)
	return g.finish()

static func _rosehip(g: Geometry, center: Vector3, size: float, pigment: Color, angle: float) -> void:
	# The fruit narrows into a dark blossom scar and a five-pointed calyx.
	var n:=Vector3(sin(angle),-.21,cos(angle)).normalized()
	var tangent:=Vector3(n.z,0,-n.x).normalized()
	var axis:=n.cross(tangent)
	var rim:=center+n*size*.984
	g.ell(center,Vector3(size*.935,size,size*1.045),pigment,Vector3(.17,angle,0),10)
	g.ell(rim,Vector3(size*.24,size*.24,size*.076),Color("5f1c25"),Vector3(.2,angle,0),6)
	for i in 5:
		var a:=i*TAU/5.
		var tip:=rim+(tangent*cos(a)+axis*sin(a))*size*.4
		var span:=(-tangent*sin(a)+axis*cos(a))*size*.105
		g.tri(rim+span,tip+n*.0015,rim-span,Color("76371e"))
	g.ell(center+Vector3(-.33,.81,.35)*size,Vector3(.175,.075,.235)*size,Color("ffaf92"),Vector3(.36,-.51,.31),6)

static func _leaf(g: Geometry, start: Vector3, reach: Vector3, width: Vector3) -> void:
	var mid:=start+reach*.46
	var ridge:=mid+Vector3.UP*.01
	var tip:=start+reach
	for side: int in [-1,1]:
		g.quad(start,mid+width*side,tip,ridge,LEAF if side>0 else Color("478739"))
	g.tube([start,ridge,tip],[.002,.0018,.0004],Color("c4db67"),4)

func _bunch() -> void:
	if not _cluster:
		var g:=Geometry.new()
		var stem:=Vector3(.028,.013,.008)
		# A berry is about a fingernail across. The loose spray spans
		# the palm, with the lowest hips sitting on the padded glove.
		var positions:Array[Vector3]=[
			Vector3(-.032,-.027,.008),Vector3(-.010,-.031,-.005),
			Vector3(.010,-.029,.007),Vector3(.026,-.026,-.009),
			Vector3(-.018,-.016,.022),Vector3(.004,-.012,.025),
			Vector3(-.015,-.006,-.017),Vector3(-.034,-.006,-.002)]
		for i in positions.size():
			var p:=positions[i]
			var radius:=.009 if i%2 else .010
			var skin:Color=[Color("c81335"),Color("e52d3c"),Color("ae1238"),Color("ec2645")][i%4]
			_rosehip(g,p,radius,skin,2.31*i)
			g.tube([p+Vector3.UP*radius*.62,stem],[.0008,.0016],Color("6a812a"),5)
		g.tube([PICK+Vector3.RIGHT*.007,stem,stem+Vector3(.023,.012,.005)],[.0009,.002,.0013],Color("6a6b27"),6)
		_leaf(g,stem,Vector3(.058,.014,-.022),Vector3(.009,-.004,.011))
		_leaf(g,stem,Vector3(-.086,.006,.028),Vector3(.009,-.004,.012))
		_cluster=g.finish()
		_rosehip(g,Vector3.ZERO,.009,Color("f13148"),2.8)
		_fruit=g.finish()
	dish.mesh=_cluster
	if not _ripe:
		_ripe=MeshInstance3D.new()
		_ripe.name="Morsel"
		_ripe.mesh=_fruit
		_ripe.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dish.add_child(_ripe)
	_ripe.position=PICK
	_ripe.show()

func _berries(g: Geometry) -> void:
	# Trail mix in a shallow folded paper pouch.
	g.loft([[-.041,.024,.021,0,0],[-.007,.049,.034,0,0]],Color("b47c48"),8)
	g.loft([[-.011,.049,.034,0,0],[-.004,.05,.035,0,0]],Color("f7c487"),8)
	for i in 7:
		var p:=Vector3(.032*sin(i*2.31),.001,.020*cos(i*2.31))
		g.ell(p,Vector3(.008,.008,.011),HONEY.darkened(.04*i),Vector3(0,i*.88,.23),8)
	_rosehip(g,Vector3(.013,.005,.003),.009,BERRY,.5)
	_rosehip(g,Vector3(-.009,.005,-.003),.009,BERRY,1.3)

func _skewer(g: Geometry) -> void:
	g.tube([Vector3(0,-0.095,0),Vector3(0,0.252,0)],[0.011,0.006],WOOD,7)
	if item=="camp_fish":
		g.ell(Vector3(0,0.168,0),Vector3(0.061,0.119,0.036),Color("d08442"),Vector3.ZERO,9)
		for side: float in [-1,1]:
			g.ell(Vector3(0.029*side,0.054,0),Vector3(0.023,0.052,0.011),CRUST,Vector3(0,0,side*0.66),6)
			g.ell(Vector3(0.026,0.228,0.025*side),Vector3.ONE*0.009,Color("251821"),Vector3.ZERO,5)
		for i in 3:
			g.ell(Vector3(-0.003,0.135+i*0.028,0.031),Vector3(0.042,0.005,0.006),PALE,Vector3(0,0,0.45),6)
	else:
		for i in 3:
			var p := Vector3(0,0.099+i*0.073,0)
			g.ell(p,Vector3(0.055,0.047,0.041),FLESH if i!=1 else CRUST,Vector3(0,0,i*0.91),6)
			if item=="fire_ribs":
				g.tube([p+Vector3.LEFT*0.07,p+Vector3.RIGHT*0.07],[0.011,0.011],PALE,5)
			elif i<2:
				g.ell(p+Vector3.UP*0.038,Vector3(0.046,0.013,0.042),LEAF if i==0 else HONEY,Vector3.ZERO,6)

func _drink(g: Geometry) -> void:
	if item=="ale":
		g.loft([[-0.09,0.067,0.067,0,0],[0.084,0.062,0.062,0,0]],WOOD,10)
		for y: float in [-0.09,0.056]:
			g.loft([[y,0.069,0.069,0,0],[y+0.021,0.069,0.069,0,0]],g.gold,10)
		g.tube([Vector3(-0.048,0.057,0),Vector3(-0.107,0.044,0),Vector3(-0.108,-0.036,0),Vector3(-0.049,-0.052,0)],[0.014],g.trim,7)
		g.ell(Vector3(0,0.083,0),Vector3(0.064,0.018,0.064),PALE,Vector3.ZERO,8)
	else:
		var tint := Color("48be8a") if item=="tonic" else Color("ee6229")
		g.loft([[-0.093,0.033,0.033,0,0],[-0.064,0.057,0.057,0,0],[0.004,0.058,0.058,0,0],[0.044,0.022,0.022,0,0],[0.093,0.02,0.02,0,0]],tint,10)
		g.loft([[-0.047,0.060,0.060,0,0],[-0.022,0.061,0.061,0,0]],PALE,10)
		g.loft([[0.081,0.027,0.027,0,0],[0.098,0.027,0.027,0,0]],g.gold,10)

func _dish_tint() -> Color:
	match item:
		"tide_chowder": return PALE
		"fern_roll": return LEAF
		"fish_pie","omelet","dune_cake": return HONEY
		"dusk_fillet": return Color("e99178")
		"sunrise_roast","feast": return CRUST
		_: return FLESH

func _lift(t: float) -> float:
	match style:
		Style.HANDFUL:
			if item=="apple":
				var lift:=smoothstep(.115,.305,t)-smoothstep(.71,.91,t)
				return lift-.12*(smoothstep(FIRST,.422,t)-smoothstep(.426,.558,t))
			return smoothstep(PLUCK,.452,t)-smoothstep(.568,.784,t)
		Style.STICK: return smoothstep(0.06,0.39,t)-smoothstep(0.62,0.96,t)
		Style.DRINK: return smoothstep(0.04,0.39,t)-smoothstep(0.73,0.99,t)
		_: return smoothstep(0.15,0.49,t)-smoothstep(0.64,0.96,t)

func nod(t: float) -> float:
	var chew:=sin((t-.5)*PI*13.)*smoothstep(.49,.56,t)*(1.-smoothstep(.74,.9,t))
	return _lift(t)*(-0.20 if style==Style.DRINK else 0.13)+(.025*chew if style!=Style.DRINK else 0.)

# Blending from a walk changes both the location and the angle of the
# wrist. Apply that angle to points outside the grip, even on the first frame.
func _wrist(i: int,target: Basis) -> Basis:
	if _hands.is_empty():return target
	var hand:=_hands[i]
	var elbow:=hand.get_parent_node_3d()
	return elbow.get_parent_node_3d().basis*elbow.basis*hand.basis

# Resolve the wrist before moving the prop. The forearm solver returns any
# residual displacement from arm limits and the walk-to-meal transition.
func _fruit_pose(t: float,mouth: Vector3,reach: Callable,weight: float) -> void:
	var lift:=_lift(t)
	var approach:=sin(lift*PI)
	var palm:=Basis(Vector3.BACK,-PI*.5)
	var offer:=Vector3(.145,.304,.318)
	if item=="apple":
		# Draw away between bites, roll a fresh cheek to the lips, and
		# turn the exposed flesh outward as the hand comes down.
		var roll:=smoothstep(.388,.582,t)-smoothstep(.735,.969,t)*1.65
		palm=Basis(Vector3.UP,.53*roll)*palm
		var rotation:=Basis(Vector3.UP,roll*PI*.5)
		var edge:=mouth+Vector3(.004,-.006,.033)
		var center:=offer.lerp(edge,lift)+Vector3(.032,.008,.068)*approach
		var grip:=center-palm*(Hands.APPLE_CENTER-GRIP)
		var delta:Vector3=reach.call(1,grip,palm,weight)
		var attached:=grip+delta+_wrist(1,palm)*(Hands.APPLE_CENTER-GRIP)
		dish.transform=Transform3D(rotation,attached)
		dish.set_blend_shape_value(0,float(t>=FIRST and t<SECOND))
		dish.set_blend_shape_value(1,float(t>=SECOND))
		return
	# The supporting hand offers the spray while the other hand closes
	# around just one berry. After separation the two wrists travel apart.
	var stand:=mouth+Vector3(.043,-.039,.029)
	var bunch:=offer.lerp(stand,lift)+Vector3(.031,-.048,.048)*approach
	var error:Vector3=reach.call(1,bunch-BUNCH_OFFSET,palm,weight)
	dish.transform=Transform3D(Basis.IDENTITY,bunch+error)
	var pick:=PICK if item=="berry" else MIX_PICK
	var seed:=dish.position+pick
	var pinch:=Basis(Vector3.FORWARD,Vector3.LEFT,Vector3.UP)
	var target:=seed.lerp(mouth+Vector3(-.003,0,.008),lift)
	target+=Vector3(-.067,.002,.046)*approach
	target+=Vector3(-.075,.034,.02)*(1.-smoothstep(.082,.191,t))
	target+=Vector3(-.246,-.045,.013)*smoothstep(.619,.875,t)
	var hand:=target-pinch*(Hands.PINCH_POINT-GRIP)
	var offset:Vector3=reach.call(0,hand,pinch,weight)
	_ripe.visible=t<SWALLOW
	_ripe.position=pick if t<PLUCK else target+offset-dish.position

# Motion is local to the spine. Aim the edible edge at the lips, with clearance
# for the nose, and solve the arms to the prop rather than pushing through the head.
func present(t: float, mouth: Vector3, reach: Callable) -> void:
	var lift := _lift(t)
	var approach := sin(lift*PI)
	var weight:=smoothstep(0.,.15,t)-smoothstep(.84,1.,t)
	var right := Vector3(-0.182,0.17,0.278)
	var left := Vector3(0.21,0.18,0.29)
	var basis_right := Basis(Vector3.RIGHT,-1.2)
	var basis_left := Basis(Vector3.RIGHT,-1.42)
	match style:
		Style.HANDFUL:
			_fruit_pose(t,mouth,reach,weight)
			return
		Style.STICK:
			var axis := Vector3(0.12,0.98,0.08).lerp(Vector3(0.56,0.70,-0.44),lift).normalized()
			var across := Vector3.RIGHT.slide(axis).normalized()
			right = right.lerp(mouth+Vector3(0,-0.015,0.038)-axis*0.255,lift)+Vector3(-0.045,0,0.102)*approach
			dish.transform = Transform3D(Basis(across,axis,across.cross(axis)),right)
			basis_right = Basis(across,axis.cross(across),axis)
		Style.DRINK:
			var tilt := -0.94*lift-0.065*sin(t*PI*7.0)*lift
			dish.basis = Basis(Vector3.RIGHT,tilt)
			var lip := Vector3(0,0.084,-0.06) if item=="ale" else Vector3(0,0.098,-0.02)
			dish.position = Vector3(-0.09,0.24,0.316).lerp(mouth+Vector3(0,0,0.018)-dish.basis*lip,lift)+Vector3(-0.058,0,0.088)*approach
			right = dish.transform*Vector3(-0.105 if item=="ale" else -0.052,-0.008,0)
			basis_right = Basis(Vector3.RIGHT,-1.33+tilt*0.48)
		_:
			var soup:=style==Style.SOUP
			var span:=Vector3(.337,.49,.337) if soup else Vector3(.402,.39,.402)
			var rim:=Vector3(-.049,.225+.04*lift,.317)
			var base:=rim-Vector3.UP*span.y*(.144 if soup else .066)
			dish.transform=Transform3D(Basis.from_scale(span),base)
			basis_right=Basis(Vector3.BACK,PI*.5)
			right=base-Vector3(.025,.021,0)
			# Swap only on contact. The return stroke carries empty cutlery.
			var current:=_empty if t<.15 or t>=.59 else _loaded
			if utensil.mesh!=current: utensil.mesh=current
			var scoop:=.152 if soup else minf(.205,dish.mesh.get_aabb().end.y-.036)
			var dip:=1.-smoothstep(.065,.147,t)
			var bite := (base+Vector3(.035+.014*dip,scoop*span.y+.034*dip,0)).lerp(mouth+Vector3(0,-.003,.016),lift)
			bite += Vector3(0.04,0.008,0.095)*approach
			var axis := Vector3(0.90,0.36,0.22).lerp(Vector3(0.59,-0.29,0.75),lift).normalized()
			left = bite+axis*0.135
			utensil.transform = Transform3D(Basis.looking_at(-axis),left)
			# Local +Z passes through the curled fingers along the handle.
			var across:=Vector3.UP.cross(axis).normalized()
			basis_left=Basis(across,axis.cross(across),axis)
	var offset: Vector3 = reach.call(0,right,basis_right,weight)
	dish.position += offset
	if style in [Style.PLATE,Style.SOUP]:
		utensil.position += reach.call(1,left,basis_left,weight)
		utensil.basis=_wrist(1,basis_left)
