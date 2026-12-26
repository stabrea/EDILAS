extends SceneTree
## Follow the real rig in spine and world space, including moving poses.
const Hero = preload("res://pilgrimage3d/hero.gd")
const Food = preload("res://pilgrimage3d/hero_food.gd")
const Hands = preload("res://pilgrimage3d/hero_hands.gd")
var checks:=0
var errors:=0
var pinch_error:=0.
var cradle_error:=0.
var utensil_error:=0.

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		errors+=1
		if errors<10:printerr("FAIL food grip ",label)

func pads(hand: MeshInstance3D) -> void:
	var shapes:=hand.mesh.surface_get_blend_shape_arrays(0)
	check(shapes.size()==4,"four grasp keys")
	if shapes.size()!=4:return
	var closed:PackedVector3Array=shapes[2][Mesh.ARRAY_VERTEX]
	var upper:=INF
	var lower:=INF
	for v in closed:
		var d:=v.distance_to(Hands.PINCH_POINT)
		if v.y>Hands.PINCH_POINT.y:upper=minf(d,upper)
		else:lower=minf(d,lower)
	print("Opposing pad distances ",upper," / ",lower," m")
	check(upper>=.006 and upper<.012 and lower>=.006 and lower<.012,"both pads touch berry")

func bites(mesh: Mesh) -> void:
	var size:=mesh.get_aabb().size
	check(size.x>.070 and size.x<.090,"apple scale")
	var shapes:=mesh.surface_get_blend_shape_arrays(0)
	check(shapes.size()==2,"two bite shapes")
	if shapes.size()!=2:return
	var base:PackedVector3Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var first:PackedVector3Array=shapes[0][Mesh.ARRAY_VERTEX]
	var second:PackedVector3Array=shapes[1][Mesh.ARRAY_VERTEX]
	var cut:=0
	var next:=0
	var lost:=0
	for i in base.size():
		if first[i].z-base[i].z>.016:
			cut+=1
			if not first[i].is_equal_approx(second[i]):lost+=1
		if first[i].x-second[i].x>.016:next+=1
	check(cut>20 and next>20 and lost==0,"two distinct permanent recessed cuts")

func run() -> void:
	var hero:=Hero.new()
	root.add_child(hero)
	hero.rotation.y=.739
	for body in 3:
		var look:=Hero.Appearance.preset(0)
		look.body=body
		var bare:=body==0
		hero.configure(look,body!=1,bare)
		var right:=hero._hands[0] as MeshInstance3D
		var left:=hero._hands[1] as MeshInstance3D
		pads(right)
		for hand:MeshInstance3D in [right,left]:
			check((hand.mesh.surface_get_material(0) is StandardMaterial3D)==bare,"bare hands in sleepwear")
		var meal:=hero._meal
		for id:String in ["berry","trail_mix","apple","stew","omelet"]:
			hero.set_meal(id)
			for frame in 101:
				var t:=frame/100.
				hero.pose(t*1.22,.45,"eat",t)
				var mouth:=hero._head.global_transform*Vector3(0,-.094,.124)
				check(meal.jaw(t)>=0. and meal.jaw(t)<=1.01,"jaw range")
				if id in ["berry","trail_mix"]:
					if frame==0:
						var diameter:=meal._ripe.mesh.get_aabb().size.y
						check(diameter>.016 and diameter<.022,"single berry scale")
					if t<Food.PLUCK:
						check(meal._ripe.position.is_equal_approx(Food.PICK if id=="berry" else Food.MIX_PICK),"attached before pinch")
					elif t<Food.SWALLOW:
						var held:=right.global_transform*Hands.PINCH_POINT
						pinch_error=maxf(pinch_error,held.distance_to(meal._ripe.global_position))
						check(right.get_blend_shape_value(2)>.999 and meal._ripe.visible,"pinch maintained")
					else:
						check(not meal._ripe.visible,"single swallow")
					if frame==50:
						check(meal._ripe.global_position.distance_to(mouth)<.011 and meal.jaw(t)>.9,"berry at open lips")
				elif id=="apple":
					if frame==0:bites(meal.dish.mesh)
					var stage:=meal.dish.get_blend_shape_value(0)+2.*meal.dish.get_blend_shape_value(1)
					check(is_equal_approx(stage,float(t>=Food.FIRST)+float(t>=Food.SECOND)),"bite phase")
					var held:=left.global_transform*Hands.APPLE_CENTER
					cradle_error=maxf(cradle_error,held.distance_to(meal.dish.global_position))
					if frame in [35,67]:
						var point:=Vector3.FORWARD if frame==35 else Vector3.RIGHT
						check((meal.dish.global_transform*(point*.039)).distance_to(mouth)<.012,"fresh cheek to lips")
				else:
					utensil_error=maxf(utensil_error,meal.utensil.global_position.distance_to(left.global_transform*Hands.GRIP))
					if frame==50:
						check(left.get_blend_shape_value(0)>.999 and right.get_blend_shape_value(3)>.999,"clasp handle, support crockery")
						check((meal.utensil.global_transform*Vector3(0,0,-.135)).distance_to(mouth)<.023,"fork or spoon to lips")
			hero.pose(2.,0.,"attack",.4)
			for hand:MeshInstance3D in [right,left]:
				for i in hand.get_blend_shape_count():check(hand.get_blend_shape_value(i)==0.,"interrupt clears finger keys")
	check(pinch_error<.001 and cradle_error<.001 and utensil_error<.001,"attached in motion")
	hero.free()
	print("Food grip ",checks," checks, ",errors," failures. Peak drift (m) berry ",pinch_error," apple ",cradle_error," cutlery ",utensil_error)
	quit(int(errors>0))
