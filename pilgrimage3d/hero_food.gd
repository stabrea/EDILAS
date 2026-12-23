extends Node3D
## Served food is visual only. Nutrition owns inventory, effects and the bite clock.
const Geometry = preload("res://pilgrimage3d/hero_mesh.gd")
const BERRY := Color("d62849")
const HONEY := Color("f7b54b")
const FLESH := Color("bd5230")
const LEAF := Color("8fbb48")
const CRUST := Color("8c3a20")
const WOOD := Color("9b643b")
const PALE := Color("ffe3a1")
const GRIP := Vector3(0,-0.076,0)
enum Style { SOUP, PLATE, HANDFUL, STICK, DRINK }

var style := Style.SOUP
var item := ""
var dish: MeshInstance3D
var utensil: MeshInstance3D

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
	match style:
		Style.HANDFUL:
			dish.basis = Basis.IDENTITY
			if item=="apple":
				preload("res://pilgrimage3d/orchard.gd").build_apple(g,Vector3.ZERO,0.06)
			else:
				_berries(g)
		Style.STICK: _skewer(g)
		Style.DRINK: _drink(g)
		_: _bowl(g)
	dish.mesh = g.finish()
	utensil.visible = style in [Style.SOUP,Style.PLATE]
	utensil.mesh = null
	if utensil.visible:
		g.tube([Vector3(0,0,0.038),Vector3(0,0,-0.115)],[0.012,0.007],WOOD,6)
		if style==Style.PLATE:
			for offset: float in [-0.01,0.0,0.01]:
				g.tube([Vector3(0,0,-0.09),Vector3(offset,0,-0.11),Vector3(offset,0,-0.155)],[0.005,0.004,0.003],g.metal,4)
			g.ell(Vector3(0,0,-0.132),Vector3(0.024,0.021,0.023),_dish_tint(),Vector3.ZERO,6)
		else:
			g.ell(Vector3(0,0,-0.135),Vector3(0.024,0.011,0.034),PALE,Vector3.ZERO,7)
			g.ell(Vector3(0,0.009,-0.135),Vector3(0.021,0.009,0.029),_dish_tint(),Vector3.ZERO,6)
		utensil.mesh = g.finish()

func _berries(g: Geometry) -> void:
	for i in 4:
		var p: Vector3 = [Vector3(-0.033,0,0),Vector3(0.025,0,-0.01),Vector3(0.009,0.036,0.022),Vector3(-0.019,0,0.043)][i]
		var berry := item=="berry" or i==1
		var skin := BERRY.darkened(0.07*i) if berry else HONEY
		g.ell(p,Vector3(0.032,0.031,0.031) if berry else Vector3(0.023,0.021,0.036),skin,Vector3.ZERO,7)
		g.ell(p+Vector3(0.008,0.018,0.018),Vector3.ONE*0.009,Color("ff9e74") if berry else PALE,Vector3.ZERO,5)
	if item=="berry":
		for sign_x: float in [-1,1]:
			g.ell(Vector3(0.033*sign_x,0.065,0.030),Vector3(0.032,0.010,0.018),LEAF,Vector3(0,0,sign_x*0.42),6)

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

func _bowl(g: Geometry) -> void:
	var plate := style==Style.PLATE
	var rim := 0.143 if plate else 0.115
	var depth := 0.029 if plate else 0.078
	g.loft([[-depth,0.064,0.064,0,0],[-depth*0.54,rim*0.85,rim*0.85,0,0],[0,rim,rim,0,0]],Color("37858e") if plate else WOOD)
	g.loft([[-0.009,rim,rim,0,0],[0.001,rim+0.004,rim+0.004,0,0]],g.gold)
	g.ell(Vector3(0,0.002,0),Vector3(0.109,0.032 if plate else 0.013,0.094),_dish_tint(),Vector3.ZERO,9)
	for i in 3:
		var angle := i*2.095
		var p := Vector3(0.067*cos(angle),0.027 if plate else 0.013,0.049*sin(angle))
		g.ell(p,Vector3(0.029,0.014,0.018),LEAF if i!=1 else PALE,Vector3(0,angle,0),6)

func _lift(t: float) -> float:
	match style:
		Style.HANDFUL: return smoothstep(0.03,0.40,t)-smoothstep(0.55,0.94,t)
		Style.STICK: return smoothstep(0.06,0.39,t)-smoothstep(0.62,0.96,t)
		Style.DRINK: return smoothstep(0.04,0.39,t)-smoothstep(0.73,0.99,t)
		_: return smoothstep(0.15,0.49,t)-smoothstep(0.64,0.96,t)

func nod(t: float) -> float:
	return _lift(t)*(-0.20 if style==Style.DRINK else 0.13)

# Motion is local to the spine. Aim the edible edge at the lips, with clearance
# for the nose, and solve the arms to the prop rather than pushing through the head.
func present(t: float, mouth: Vector3, reach: Callable) -> void:
	var lift := _lift(t)
	var approach := sin(lift*PI)
	var right := Vector3(-0.182,0.17,0.278)
	var left := Vector3(0.21,0.18,0.29)
	var basis_right := Basis(Vector3.RIGHT,-1.2)
	var basis_left := Basis(Vector3.RIGHT,-1.42)
	match style:
		Style.HANDFUL:
			dish.position = left.lerp(mouth+Vector3(0.013,-0.026,0.054),lift)+Vector3(0.062,0,0.092)*approach
			dish.scale = Vector3.ONE*maxf(0.001,1.0-smoothstep(0.44,0.61,t))
			left = dish.position-Vector3(0.01,0.05,0.008)
			basis_left = Basis(Vector3.BACK,-1.35)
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
			dish.transform = Transform3D(Basis.IDENTITY,Vector3(-0.049,0.225+0.04*lift,0.317))
			right = dish.position-Vector3(0.09,0.033,0)
			var bite := (dish.position+Vector3(0.035,0.028,0)).lerp(mouth+Vector3(0,-0.003,0.031),lift)
			bite += Vector3(0.04,0.008,0.095)*approach
			var axis := Vector3(0.90,0.36,0.22).lerp(Vector3(0.59,-0.29,0.75),lift).normalized()
			left = bite+axis*0.135
			utensil.transform = Transform3D(Basis.looking_at(-axis),left)
			basis_left = Basis(Vector3.RIGHT,-2.0-lift*0.58)
	# Settle from and back into the underlying locomotion pose. During that
	# transition carry props with the wrist instead of leaving them hovering.
	var weight := smoothstep(0.0,0.15,t)-smoothstep(0.84,1.0,t)
	if style!=Style.HANDFUL:
		var offset: Vector3 = reach.call(0,right,basis_right,weight)
		dish.position += offset
	if style in [Style.HANDFUL,Style.PLATE,Style.SOUP]:
		var offset: Vector3 = reach.call(1,left,basis_left,weight)
		if style==Style.HANDFUL:
			dish.position += offset
		else:
			utensil.position += offset
