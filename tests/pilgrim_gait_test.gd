extends SceneTree
## Measure the rendered rig in world space over several full field strides.
const Hero = preload("res://pilgrimage3d/hero.gd")
const Stance = preload("res://journey/stance.gd")
const HEEL := Vector3(0,-0.111,-0.088)
const TOE := Vector3(0,-0.111,0.214)
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures<=12: printerr("FAIL pilgrim gait ",why)

func frame(hero: Hero, time: float, speed: float, sprint: float, action: String) -> void:
	var anchor := hero.transform
	hero.pose(time*lerpf(1.0,Stance.RUN,sprint),speed,action,0.55)
	hero.trail_pose(time,speed,0.0,sprint,-1.0,false)
	check(hero.transform==anchor,"animation moved the simulation anchor")
	var head:=hero._head.global_basis
	check(head.is_finite() and absf(head.determinant()-1.)<.012,"head maintains natural volume")

func stride(hero: Hero, hz: int, sprint: float) -> Vector2:
	var dt := 1.0/hz
	var pace := 4.10*lerpf(1.0,Stance.RUN,sprint)
	var previous: Array[Vector3] = [Vector3.INF,Vector3.INF]
	var support: Array[int] = [0,0]
	var slip := 0.0
	var lift := 0.0
	var lean := 0.0
	var arm_swing := 0.0
	var twist := 0.0
	var low := INF
	var high := -INF
	frame(hero,0,0,sprint,"idle")
	for tick in range(1,3*hz+1):
		hero.position.z += dt*pace
		frame(hero,tick*dt,minf(tick*dt*10,1),sprint,"walk")
		if tick<=hz: continue
		for i in 2:
			var boot := hero._feet[i].global_transform
			var knee := hero._knees[i].global_position
			check(absf(knee.distance_to(hero._thighs[i].global_position)-Hero.UPPER)<0.0001,"thigh length")
			check(absf(knee.distance_to(boot.origin)-Hero.LOWER)<0.0001,"shin length")
			var heel := boot*HEEL
			var toe := boot*TOE
			check(minf(heel.y,toe.y)>-0.005,"sole below ground")
			lift = maxf(lift,boot.origin.y-0.111)
			if maxf(absf(heel.y),absf(toe.y))<0.003:
				if previous[i].is_finite():
					slip = maxf(slip,previous[i].distance_to(heel))
					support[i] += 1
				previous[i] = heel
			else:
				previous[i] = Vector3.INF
		# Integrate signed separation over complete steps to allow phase lag.
		var hands := hero._hands[0].global_position.z-hero._hands[1].global_position.z
		var feet := hero._feet[0].global_position.z-hero._feet[1].global_position.z
		arm_swing += hands*feet*dt
		twist += hero._root.global_basis.x.z*hero._body.global_basis.x.z*dt
		lean += hero._body.global_basis.y.z*dt*0.5
		low = minf(low,hero._root.position.y)
		high = maxf(high,hero._root.position.y)
	print("Gait ",hz," Hz, ",pace," m/s, support ",support,", max slip ",slip,", lift ",lift,", lean ",lean,", swing ",arm_swing,", twist ",twist)
	check(mini(support[0],support[1])>=4,"both boots maintain contact")
	check(slip<0.006,"planted boot slides")
	check(high-low>0.012 and high-low<0.15,"pelvis loads and releases")
	check(arm_swing< -0.01,"hands oppose legs")
	check(twist< -0.0001,"shoulders counter pelvic twist")
	var grip := hero._weapon.global_transform*Hero.Hands.GRIP
	check(hero._weapon.visible and hero._body.to_local(grip).z< -0.08,"sword carried behind shoulders")
	var last_foot := hero._feet[0].global_transform
	var last_hand := hero._hands[0].global_transform
	frame(hero,3.0,1.0,sprint,"walk")
	check(last_foot.is_equal_approx(hero._feet[0].global_transform) and last_hand.is_equal_approx(hero._hands[0].global_transform),"repeat frame does not advance")
	return Vector2(lift,lean)

func corner(hero: Hero, hz: int) -> void:
	var dt := 1.0/hz
	var bank := 0.0
	for tick in range(1,hz+1):
		var time := tick*dt
		hero.rotation.y = PI*0.5*smoothstep(0,0.5,time)
		if time<=0.5: hero.position += hero.basis.z*dt*4.10
		frame(hero,3.0+time,clampf((0.6-time)*10,0,1),0,"walk" if time<=0.5 else "idle")
		check(hero._head.global_transform.is_finite() and hero._body.global_basis.y.y>0.8,"upright through corner")
		if time<=0.5: bank = maxf(bank,absf(hero.basis.x.dot(hero._body.global_basis.y)))
	check(bank>0.035,"torso banks into turn")
	for foot: Node3D in hero._feet:
		check(absf((foot.global_transform*HEEL).y)<0.006 and absf((foot.global_transform*TOE).y)<0.006,"both feet settle at rest")
	frame(hero,4.0+dt,0,0,"attack")
	check(hero._weapon.visible and hero._weapon.global_transform.is_equal_approx(hero._hands[0].global_transform),"attack restores grip")

func walking() -> void:
	# The thumbstick can produce a genuine walk before field jogging.
	for pace: float in [1.0,1.32,1.87]:
		var hero := Hero.new()
		root.add_child(hero)
		hero.configure(Hero.Appearance.preset(0),false)
		var overlap := 0
		var contacts := 0
		var total := 0
		frame(hero,0,0,0,"idle")
		for tick in range(1,301):
			hero.position.z += pace/60.0
			frame(hero,tick/60.0,1.0,0,"walk")
			if tick<=60: continue
			var down := 0
			for foot in hero._feet:
				var boot := foot.global_transform
				var sole := minf((boot*HEEL).y,(boot*TOE).y)
				check(sole> -0.002,"heel and toe stay above floor during walk")
				if sole<0.0005: down += 1
			check(down>0,"walking never enters flight")
			if down==2: overlap += 1
			contacts += down
			total += 2
		var fraction := float(contacts)/total
		print("Walking ",pace," m/s, contact fraction ",fraction,", overlapping frames ",overlap)
		check(fraction>0.56 and fraction<0.66 and overlap>15,"walking support and weight transfer")
		hero.free()

func field_walk() -> void:
	var game := preload("res://core/session.gd").new()
	var field := preload("res://view/field.gd").new()
	var cast := preload("res://pilgrimage3d/ensemble.gd").new()
	root.add_child(field)
	root.add_child(cast)
	game.begin(1,1927,1)
	field._world = game.world
	cast._dt = 1.0/60.0
	cast._pilgrim(game.s,{},false,field.angling)
	var start := game.s.pos
	var half_stride := false
	var hero := cast.hero
	for tick in 60:
		game.step(cast._dt,{"move":Vector2.UP*(1.32/4.1)})
		cast._pilgrim(game.s,{},false,field.angling)
		if tick>12 and hero._feet[0].global_position.y>0.18: half_stride = true
	check(absf(game.s.pos.distance_to(start)-1.32)<0.01,"partial stick preserves travel speed")
	check(half_stride and hero._gait.run<0.001,"field chooses walking gait")
	check((hero._hands[0] as MeshInstance3D).get_blend_shape_value(0)>0.90,"release fingers during travel")
	game.s.battle.aggro = true
	cast._pilgrim(game.s,{},false,field.angling)
	check(hero._weapon.transform.is_equal_approx(Transform3D.IDENTITY),"ready weapon under threat")
	check((hero._hands[0] as MeshInstance3D).get_blend_shape_value(0)<0.01,"grasp weapon under threat")
	cast.free()
	field.free()

func run() -> void:
	field_walk()
	walking()
	for hz: int in [30,60]:
		var walk := Vector2.ZERO
		for sprint: float in [0.0,1.0]:
			var hero := Hero.new()
			root.add_child(hero)
			var look := Hero.Appearance.preset(0)
			look.body = 1 if hz==30 else 2
			hero.configure(look,hz==60)
			hero.equip("sword")
			var motion := stride(hero,hz,sprint)
			if sprint==0:
				walk = motion
				corner(hero,hz)
			else:
				check(motion.x>walk.x+0.01 and motion.y>walk.y+0.025,"sprint increases lift and forward lean")
			hero.free()
	print("Pilgrim gait ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
