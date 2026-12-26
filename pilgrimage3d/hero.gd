extends Node3D
## One rig for the pilgrim in the wardrobe, settlements and duels.
## The origin is between the feet, local +Z faces the target.
const WeaponForms = preload("res://pilgrimage3d/weapon_forms.gd")
const Inventory = preload("res://craft/gear.gd")
const Geometry = preload("res://pilgrimage3d/hero_mesh.gd")
const Appearance = preload("res://actors/appearance.gd")
const Face = preload("res://pilgrimage3d/hero_face.gd")
const FacialMotion = preload("res://pilgrimage3d/hero_expression.gd")
const Clothes = preload("res://pilgrimage3d/hero_wardrobe.gd")
const Hands = preload("res://pilgrimage3d/hero_hands.gd")
const Drape = preload("res://pilgrimage3d/hero_drape.gd")
const Limbs = preload("res://pilgrimage3d/hero_limbs.gd")
const Food = preload("res://pilgrimage3d/hero_food.gd")
const HIP := 0.918
const UPPER := 0.416
const LOWER := 0.398
var _root: Node3D
var _body: Node3D
var _head: Node3D
var _cape: Node3D
var _scarf: Node3D
var _hands: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _shoulders: Array[Node3D] = []
var _thighs: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _fins: Array[MeshInstance3D] = []
var _wear_fins := false
var _weapon: MeshInstance3D
var _offhand: MeshInstance3D
var _meal: Food
var _meal_item := "stew"
var _carried: MeshInstance3D
var _bite_owner := -1
var _bite_id := 0
var _bite_start := -1.0
var _bite_done := false
var _kit := {}
var _weapon_name := "sword"
var _armor := ""
var _appearance := {}
var _detailed := false
var _width := 1.0
var _geo := Geometry.new()
var _crouch := 0.0
var _drapery := Drape.new()
var _strike_kind := "quick"
var battle_ready := false
var expression := FacialMotion.new()
var _years := 23
var _guard_time := -10.0
var _guard_load := 0.0
var _gait := preload("res://pilgrimage3d/hero_gait.gd").new()
var _travel := false
var _threat := false
var _travel_breath := 0.0
var _travel_heave := 0.0
var _travel_expression := Basis.IDENTITY
var _exertion := preload("res://pilgrimage3d/exertion.gd").new()

func set_exertion(stamina: float, cap: float, combat: bool, dt: float, reduced: bool, session_id: int) -> void:
	if _exertion.owner_id!=session_id:
		_gait.reset()
	_threat = combat
	_exertion.step(stamina,cap,combat,dt,reduced,session_id)

func set_years(years: int) -> void:
	var age:=clampi(years,23,78)
	if age==_years:return
	_years=age
	if is_instance_valid(_head):
		expression.rebuild(_head as MeshInstance3D,_geo,_appearance,_detailed,_years)

func set_strike_kind(kind: String) -> void:
	_strike_kind = kind if kind in ["heavy","drop"] else "quick"

func set_crouch(amount: float) -> void:
	_crouch = clampf(amount,0.0,1.0)

func set_fins(enabled: bool) -> void:
	if enabled == _wear_fins:
		return
	_wear_fins = enabled
	if not enabled:
		for fin: MeshInstance3D in _fins:
			fin.hide()

func _show_fins(swim: bool) -> void:
	if swim and _wear_fins and _fins.is_empty():
		for foot: Node3D in _feet:
			var fin := MeshInstance3D.new()
			fin.name = "ReedFin"
			fin.mesh = preload("res://pilgrimage3d/reed_fins.gd").mesh()
			foot.add_child(fin)
			_fins.append(fin)
	for fin: MeshInstance3D in _fins:
		fin.visible = swim and _wear_fins

func _node(parent: Node3D, label: String, offset: Vector3) -> Node3D:
	var part := Node3D.new()
	part.name = label
	parent.add_child(part)
	part.position = offset
	return part

func _mesh(parent: Node3D, label: String, offset: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = _geo.finish()
	parent.add_child(part)
	part.position = offset
	return part

# Mirror the active bonus in Workshop. A spare in the pack or an empty
# equipment slot must never change the player's silhouette.
static func armor_for(s: Inventory.State) -> String:
	var kind: String = s.craft.get("armor","")
	return kind if kind in Inventory.ARMOR and s.count(kind)>0 else ""

func _tunic() -> void:
	Clothes.build(_geo, _appearance, _detailed, _armor)
	_geo.finish_type = Vector2(0.65,0.0) # Skin, not the metal of the previous clasp.
	_geo.loft([[1.40,0.082,0.078,0,-0.016],[1.49,0.069,0.074,0,0],[1.58,0.079,0.078,0,0.008]],_geo.skin.darkened(0.14))

func set_armor(kind: String) -> void:
	if kind==_armor:
		return
	var equipped := Inventory.base(kind)
	if equipped not in Inventory.ARMOR:
		equipped = ""
	if equipped==_armor:
		return
	_armor = equipped
	if not is_instance_valid(_root) or _geo.sleepwear:
		return
	# Preserve the existing sockets, hand poses, cloth momentum and wetness.
	_tunic()
	_body.get_node("Anatomy").redress(self,_geo.finish())
	for i in 2:
		Limbs.upper_arm(_geo,_appearance,_detailed,-1.0 if i==0 else 1.0,_armor)
		(_shoulders[i] as MeshInstance3D).mesh = _geo.finish()
	Drape.cape(_geo,_appearance,_detailed,_armor)
	(_cape as MeshInstance3D).mesh = _geo.finish()

func set_climate(indoors:bool, rain:float)->void:
	_drapery.set_climate(indoors,rain)

func configure(look: Dictionary, detailed: bool = true, sleepwear: bool = false) -> void:
	var clean := Appearance.normalize(look)
	if clean == _appearance and _geo.sleepwear == sleepwear and _detailed == detailed and is_instance_valid(_root):
		return
	if is_instance_valid(_root):
		_root.free()
	_thighs.clear()
	_knees.clear()
	_feet.clear()
	_fins.clear()
	_shoulders.clear()
	_elbows.clear()
	_hands.clear()
	_appearance = clean
	_guard_time = -10.0
	_detailed = detailed
	_width = [1.0,0.866,1.14][clean.body]
	_geo.paint(clean, Appearance.SWATCHES.skin[clean.skin], Appearance.SWATCHES.color[clean.color])
	_geo.sleepwear = sleepwear
	_root = _node(self,"Hips",Vector3(0,HIP,0))
	_body = _node(_root,"Spine",Vector3.ZERO)
	_tunic()
	_mesh(_body,"Tunic",Vector3(0,-HIP,0)).scale = Vector3(_width,1.0,lerpf(_width,1.0,0.35))
	_head = MeshInstance3D.new()
	_head.name = "Head"
	_body.add_child(_head)
	_head.position = Vector3(0,1.675-HIP,0.012)
	expression.rebuild(_head as MeshInstance3D,_geo,clean,detailed,_years)
	Drape.cape(_geo,clean,detailed,_armor)
	_cape = _mesh(_body,"Mantle",Vector3(0,1.432-HIP,-0.097))
	_cape.scale = Vector3(_width,1,1)
	Drape.tails(_geo,detailed)
	_scarf = _mesh(_body,"Scarf",Vector3(0.052,1.468-HIP,-0.108))
	_drapery.bind_garments(_cape as MeshInstance3D,_scarf as MeshInstance3D)
	for side: float in [-1.0,1.0]:
		var suffix := "Right" if side<0 else "Left"
		Limbs.upper_arm(_geo,clean,detailed,side,_armor)
		var shoulder := _mesh(_body,"Shoulder"+suffix,Vector3(0.228*side*_width,1.363-HIP,0))
		Limbs.forearm(_geo,clean,detailed,side)
		var elbow := _mesh(shoulder,"Elbow"+suffix,Vector3(0,-0.307,0))
		Hands.hand(_geo,side,detailed)
		var hand := _mesh(elbow,"Grip"+suffix,Vector3(0,-0.261,0))
		hand.mesh = Hands.articulate(_geo,hand.mesh,side,detailed)
		_shoulders.append(shoulder)
		_elbows.append(elbow)
		_hands.append(hand)
		Limbs.thigh(_geo,clean,detailed,side)
		var thigh := _mesh(_root,"Thigh"+suffix,Vector3(0.106*_width*side,0,0))
		Limbs.shin(_geo,clean,detailed,side)
		var knee := _mesh(thigh,"Knee"+suffix,Vector3(0,-UPPER,0))
		Limbs.foot(_geo,clean,detailed,side)
		var foot := _mesh(knee,"Boot"+suffix,Vector3(0,-LOWER,0))
		_thighs.append(thigh)
		_knees.append(knee)
		_feet.append(foot)
	Limbs.bind(self)
	_kit.clear()
	_weapon = MeshInstance3D.new()
	_weapon.name = "Weapon"
	_hands[0].add_child(_weapon)
	_meal = Food.new()
	_meal.name = "Meal"
	_body.add_child(_meal)
	_meal.hide()
	pose(0.0,0.0,"idle",0.0)

func equip(weapon: String) -> void:
	var id:=Inventory.base(weapon)
	_weapon_name=id if id in Inventory.WEAPONS else "sword"

func _weapon_mesh(id: String) -> ArrayMesh:
	if not _kit.has(id):
		WeaponForms.make(_geo,id,_detailed)
		_kit[id] = _geo.finish()
	return _kit[id]

func _pair(model:ArrayMesh,kind:String)->void:
	if kind not in WeaponForms.PAIRED:
		if is_instance_valid(_offhand):_offhand.hide()
		return
	if not is_instance_valid(_offhand):
		_offhand=MeshInstance3D.new()
		_offhand.name="SecondGrip"
		_weapon.add_child(_offhand)
	if _offhand.mesh!=model:_offhand.mesh=model
	_offhand.show()

func meal_phase(s: RefCounted, free_hands: bool, reduced: bool) -> float:
	var current:=int(s.get_meta(&"serving_id",0))
	if current<=0:return -1.0
	if _bite_owner!=s.get_instance_id() or _bite_id!=current:
		_bite_owner=s.get_instance_id()
		_bite_id=current
		_bite_start=-1.0
		_bite_done=false
	if _bite_done:return -1.0
	var now:=float(s.elapsed)
	var age:=now-float(s.flags.get("last_meal_at",-10.0))
	if age<0.0 or age>2.8 or s.hp<=0:
		_bite_done=true
		return -1.0
	# Combat takes priority. An interrupted lift can restart after the
	# move, but never repeat a completed bite or postpone another input.
	if not free_hands:
		if _bite_start>=0 and now-_bite_start>=(Food.FIRST*1.22 if s.flags.get("last_meal_item","")=="apple" else .69):_bite_done=true
		_bite_start=-1.0
		return -1.0
	if _bite_start<0:_bite_start=now
	var phase:=(now-_bite_start)/1.22
	if phase>=1.0:
		_bite_done=true
		return -1.0
	return .20 if reduced else phase

func _carry_for_meal(model: ArrayMesh, kind: String) -> void:
	if not _meal.visible:
		if is_instance_valid(_carried):_carried.hide()
		return
	if not is_instance_valid(_carried):
		_carried=MeshInstance3D.new()
		_carried.name="Stowed"
		_carried.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_body.add_child(_carried)
	_carried.mesh=model
	_carried.transform=_back_carry(kind)
	_carried.show()

func _back_carry(kind: String) -> Transform3D:
	var along:=Vector3(.57,-.82,-.16).normalized()
	# Present the flat of the blade across the back. The quillons lie
	# parallel to the mantle rather than pointing into the shoulder.
	var normal:=Vector3.FORWARD.slide(along).normalized()
	var frame:=Basis(normal,along.cross(normal),along)
	var grip:=Vector3(-.259,.535,-.247)
	if kind in ["bow","staff","spear","hammer","scythe","totem"]:grip=Vector3(-.01,.207,-.31)
	if kind=="shield":
		frame=Basis(Vector3.UP,PI)
		grip=Vector3(.009,.223,-.282)
	if kind in ["fists","claws"]:
		frame=Basis(Vector3.UP,PI)
		grip=Vector3(.064,.023,-.25)
	if kind=="crossbow":
		frame=Basis(Vector3.RIGHT,PI*.43)
		grip=Vector3(0.,.368,-.30)
	return Transform3D(frame,grip-frame*Food.GRIP)

func set_meal(item: String) -> void:
	_meal_item = item

# Two fixed-length arm segments meet a moving grip. Aim the elbow outwards
# so a narrow or broad body can use the same mouth-relative motion.
func _reach_food(i: int, grip: Vector3, orientation: Basis, weight: float) -> Vector3:
	var origin := _shoulders[i].position
	var delta := grip-orientation*Food.GRIP-origin
	var axis := delta.normalized()
	var d := clampf(delta.length(),0.047,0.567)
	var along := (0.307*0.307-0.261*0.261+d*d)/(2*d)
	var pole := Vector3(-0.42 if i==0 else 0.42,-1,0).slide(axis).normalized()
	var elbow := axis*along+pole*sqrt(maxf(0,0.307*0.307-along*along))
	var x := axis.cross(pole).normalized()
	var arm_y := -elbow.normalized()
	var forearm_y := (elbow-axis*d).normalized()
	var shoulder := Basis(x,arm_y,x.cross(arm_y))
	var forearm := Basis(x,forearm_y,x.cross(forearm_y))
	_shoulders[i].basis = _shoulders[i].basis.slerp(shoulder,weight)
	_elbows[i].basis = _elbows[i].basis.slerp(shoulder.transposed()*forearm,weight)
	_hands[i].basis = _hands[i].basis.slerp(forearm.transposed()*orientation,weight)
	var palm := _shoulders[i].transform*_elbows[i].transform*_hands[i].transform*Food.GRIP
	return palm-grip

# One full cycle advances 2.19 m at the ordinary field speed. A planted
# foot moves back at 4.10 m/s relative to the hips. The return curve has
# equal end velocities, so heel contact and toe-off never snap backwards.
const CADENCE := 11.75
const PLANT := 0.855
const RATE := 4.10/CADENCE

static func _step_arc(gait: float, side: float) -> Vector3:
	var phase := fposmod(gait-side*PI/2.0+PI,TAU)-PI
	if absf(phase)<=PLANT:
		return Vector3(-phase*RATE,0,0)
	var sweep := TAU-2*PLANT
	var u := (fposmod(phase,TAU)-PLANT)/sweep
	var stride := PLANT*RATE*(2*smoothstep(0.0,1.0,u)-1.0)-sweep*RATE*u*(u-1.0)*(2*u-1.0)
	var arc := sin(PI*u)
	var lift := arc*arc*(0.165+0.046*sin(TAU*u))
	var toe := arc*arc*(0.32+0.65*sin(TAU*u))
	return Vector3(stride,lift,toe)

# Two-link solve for a planted sole, heel lift, and a knee that always bends forward.
func _stance(i: int, stride: float, lift: float, toe: float, side: float) -> void:
	var rise := _root.position.y-0.111-lift
	var d := clampf(Vector2(rise,stride).length(),0.08,UPPER+LOWER-0.0001)
	var hip := atan2(-stride,rise)-acos(clampf((d*d+UPPER*UPPER-LOWER*LOWER)/(2*d*UPPER),-1,1))
	var bend := acos(clampf((d*d-UPPER*UPPER-LOWER*LOWER)/(2*UPPER*LOWER),-1,1))
	_thighs[i].rotation = Vector3(hip,side*0.105,side*0.04)
	_knees[i].rotation = Vector3(bend,0,0)
	_feet[i].rotation = Vector3(toe-bend-hip,0,-side*0.04)

# A swing changes speed at contact. The legs are already braced as the
# shoulder turns, then the weapon travels through the target before braking.
func _blade_line(t: float, heavy: bool, drop: bool, weight: float) -> void:
	var charge := smoothstep(0.0,0.295,t)
	var recover := smoothstep(0.704,1.0,t)
	var sweep := smoothstep(0.37,0.73,t)
	var finish := 1.0-recover
	var direction := sweep*2.0-1.0
	# The hilt stays under the fingers as the blade crosses the body. Orient
	# it in character space, without inheriting an extra turn from the elbow.
	var pitch := -0.08+direction*0.29
	var yaw := 0.1+direction*1.28
	var roll := 1.12
	if heavy:
		pitch = -0.14+direction*(1.08 if direction<0.0 else 0.815)
		yaw = 0.07+direction*0.96
		roll = 0.56
	if drop:
		# The downward cut lodges near the floor, then rebounds, rather
		# than continuing a full circle through the stone.
		pitch = 0.49+minf(direction,0.0)*1.35-0.24*smoothstep(0.55,0.70,t)
		yaw = 0.06+direction*0.21
		roll = 0.12
	var arm := _body.basis*_shoulders[0].basis*_elbows[0].basis
	var angle := Basis.from_euler(Vector3(pitch,yaw,roll))
	var rest := Basis.from_euler(Vector3(0.52,-0.36,-0.16))
	var goal := rest.slerp(angle,charge*finish)
	var actual := arm*_hands[0].basis
	_hands[0].basis = arm.transposed()*actual.slerp(goal,weight)

func pose(time: float, speed: float, action: String, phase: float) -> void:
	if not is_instance_valid(_root):
		return
	var move := clampf(speed,0.0,1.0)
	var t := clampf(phase,0.0,1.0)
	var gait := time*CADENCE
	var rest := sin(time*2.24)
	var effort := _exertion.load_factor
	var cycle := _exertion.phase
	# Inhalation and release have asymmetric timing. The shoulder girdle
	# lifts on the inhale while the head stays level with the road.
	var pant := sin(cycle)+0.17*sin(2*cycle)
	var breath := 0.0 if _exertion.still else lerpf(rest,pant,effort)
	var tired := effort if action in ["idle","walk","guard"] else 0.0
	var heave := tired*(1.0-0.64*move)
	var shoulder_rise := heave*(0.006+0.012*breath)
	var chop := action=="chop"
	var striking := action=="attack" or chop
	var wind := (smoothstep(0.0,0.32,t)-smoothstep(0.32,0.55,t)) if striking else 0.0
	var strike := (smoothstep(0.32,0.55,t)-smoothstep(0.55,1.0,t)) if striking else 0.0
	var follow := (smoothstep(0.55,0.68,t)-smoothstep(0.68,1.0,t)) if striking else 0.0
	var cutting := action=="attack" and _weapon_name in ["sword","axe"]
	var drop := cutting and _strike_kind=="drop"
	var heavy := cutting and (_strike_kind=="heavy" or drop)
	var load := smoothstep(0.0,0.30,t)-smoothstep(0.30,0.55,t) if cutting else 0.0
	var thrust := smoothstep(0.30,0.55,t)-smoothstep(0.55,0.71,t) if cutting else 0.0
	var brake := smoothstep(0.55,0.71,t)-smoothstep(0.71,1.0,t) if cutting else 0.0
	var drive := load+thrust+brake
	var guard := 0.0
	if action=="guard":
		_guard_time = time
		_guard_load = 1.0-0.16*smoothstep(0.22,1.0,t)
		guard = _guard_load
	elif action in ["idle","walk"] and time>_guard_time:
		guard = _guard_load*(1.0-smoothstep(0.0,0.115,time-_guard_time))
	else:
		_guard_time = -10.0
	# A loose, weight-bearing stance in a duel. The weapon stays low
	# enough to distinguish this from an actual block.
	if battle_ready and action in ["idle","walk","attack"] and _weapon_name in ["sword","axe"]:
		var ready := (0.41+0.048*breath)*(1.0-move)*(1.0-drive)
		guard = maxf(guard,ready)
	var flinch := smoothstep(0,0.17,t)-smoothstep(0.17,0.84,t) if action=="hit" else 0.0
	var recoil := smoothstep(0,0.31,t)-smoothstep(0.31,1,t) if action=="hit" else 0.0
	var roll := sin(t*PI) if action=="dodge" else 0.0
	var tuck := sin(t*PI) if action=="jump" else 0.0
	_meal.visible = action=="eat"
	if _meal.visible:
		_meal.prepare(_geo,_meal_item)
	var nod := _meal.nod(t) if _meal.visible and not _exertion.still else 0.0
	var fish := action=="fish"
	var swim := action=="swim"
	_show_fins(swim)
	var fall := smoothstep(0,1,t) if action=="death" else 0.0
	var kind := "axe" if chop else _weapon_name
	var attack := wind+strike
	var duck := _crouch if action in ["idle","walk","guard","attack","hit"] else 0.0
	var walk := move*(1.0-attack*0.8)*(1.0-guard*0.6)
	if cutting:
		walk = move*(1.0-drive)
	var bounce := (0.053-cos(2.0*gait)*0.027)*move
	bounce += heave*(0.047-0.012*breath)
	if cutting: bounce *= 1.0-drive
	_root.position = Vector3(0.016*sin(gait)*walk,HIP+0.004*breath-bounce-0.135*strike-0.053*(wind+guard)-0.10*flinch-0.47*roll-0.20*tuck-0.69*fall,0)
	# Counterbalance a cut over the lead knee. Only the skeleton moves,
	# leaving the simulation, collision shape and foot shadow at the origin.
	var shift := -0.115*load+(0.225 if heavy else 0.163)*thrust+0.126*brake
	if drop: shift *= 0.48
	shift -= 0.134*flinch+0.034*guard
	if cutting:
		_root.position.y += 0.135*strike+0.053*wind
		_root.position.y -= (0.146 if heavy else 0.088)*load+(0.205 if heavy else 0.143)*thrust+(0.181 if heavy else 0.117)*brake
		if drop: _root.position.y -= 0.131*thrust+0.06*brake
	_root.position.y -= 0.046*guard+0.066*recoil
	_root.rotation = Vector3(smoothstep(0,1,t)*TAU if action=="dodge" else -1.53*fall,0,0)
	_root.position.y = lerpf(_root.position.y,0.409+0.012*breath,duck)
	_root.position.z = lerpf(shift,-0.22,duck)
	_body.rotation = Vector3(move*0.125+0.226*strike-0.125*wind-0.25*flinch+0.14*guard+0.8*roll+0.32*tuck,0.103*cos(gait)*walk-0.61*wind+0.263*strike+0.41*follow-0.28*guard,0.021*sin(gait)*walk-0.11*flinch)
	if cutting:
		_body.rotation.x = move*0.125*(1.0-drive)-(0.193 if heavy else 0.083)*load+(0.369 if heavy else 0.244)*thrust+(0.47 if heavy else 0.236)*brake
		if drop: _body.rotation.x += 0.305*thrust+0.25*brake
		_body.rotation.y = 0.103*cos(gait)*walk+(-0.74*load+0.459*thrust+0.944*brake)*(0.36 if drop else 1.0)
		_body.rotation.z += (0.14*load-0.125*brake)*(1.0 if heavy else 0.54)
	_body.rotation.y -= 0.37*flinch
	_body.rotation.x += 0.18*recoil-0.21*flinch
	_body.rotation.x += heave*(0.225-breath*0.073)
	_body.rotation.x = lerpf(_body.rotation.x,0.91+strike*0.09,duck)
	# Rebuild from a unit frame. Reusing the previous pose's residual
	# scale here squares the error each time we extract a gaze delta.
	_head.basis = Basis.IDENTITY
	_head.rotation = Vector3(-_body.rotation.x*0.60+breath*0.019+nod-0.31*duck,-_body.rotation.y*0.67+0.052*sin(time*1.37),0.026*sin(time*1.31))
	_head.rotation.x += heave*(0.078-0.021*breath)*(1.0-duck)
	_head.rotation.x -= 0.168*flinch
	_head.rotation.z += 0.172*flinch
	_drapery.pose(time,move,action,t,_body.rotation,_exertion.still,transform)
	_cape.rotation.x += 0.24*brake+0.22*recoil+0.183*thrust
	_cape.rotation.y -= 0.32*brake
	_scarf.rotation.y += 0.57*thrust+0.28*brake
	_weapon.visible = not swim and not _meal.visible and not fish
	var weapon_mesh := _weapon_mesh(kind)
	_carry_for_meal(weapon_mesh,kind)
	if _weapon.mesh != weapon_mesh:
		_weapon.mesh = weapon_mesh
	_weapon.transform = Transform3D.IDENTITY
	_pair(weapon_mesh,kind)
	_meal.fingers(_hands,t)
	for i in 2:
		var side := -1.0 if i==0 else 1.0
		var swing := side*cos(gait)*walk
		var step := _step_arc(gait,side)*walk
		var stride := step.x-0.04*side*(1.0-walk)+side*(wind*0.12-strike*0.18)
		var plant := 0.0
		if cutting:
			# Front boot takes the step. The rear sole stays put through
			# impact instead of travelling along with the pelvis.
			var front := (0.485 if heavy else 0.371) if i==0 else -0.147
			var set_foot := smoothstep(0.143,0.505,t) if i==0 else smoothstep(0.0,0.29,t)
			set_foot -= smoothstep(0.757,1.0,t)
			stride = lerpf(step.x-0.04*side*(1.0-walk),front,set_foot)
			if i==0:
				plant = 0.078*sin(PI*set_foot)
		stride -= side*(0.187*guard+0.129*recoil)+shift
		stride = lerpf(stride,0.22-side*0.18,duck)
		_stance(i,stride,step.y+plant+tuck*(0.1 if i==0 else 0.26),step.z-0.30*tuck,side)
		_shoulders[i].position.y = 1.363-HIP+shoulder_rise*(1.0-duck)
		var upper := 0.18+0.62*swing+0.027*breath-heave*0.19
		var bend := -0.34-0.43*move-heave*0.12+0.14*swing
		var out := 0.168+0.022*sin(time*1.3)+0.05*move
		var yaw := 0.0
		var blade := 0.0
		if cutting:
			if i==0:
				blade = 0.53
				var rest_weight := 1.0-drive
				upper = upper*rest_weight+(-2.39 if heavy else -0.89)*load+(-1.79 if heavy else -1.57)*thrust-1.12*brake
				bend = bend*rest_weight-0.97*load-0.182*thrust-0.41*brake
				out = out*rest_weight+(0.295 if heavy else 0.83)*load+0.12*thrust+0.19*brake
				yaw = -0.36*rest_weight-0.26*load-0.23*thrust+0.26*brake
				if drop:
					upper += 0.31*thrust+0.27*brake
					yaw += 0.37*thrust
			else:
				# Free hand leads the windup and sweeps back for balance.
				upper = upper*(1.0-drive)-0.99*load+0.94*thrust+0.66*brake
				bend = bend*(1.0-drive)-0.71*load-0.36*thrust-0.62*brake
				out += 0.21*load+0.32*thrust+0.18*brake
		elif i==0:
			yaw = -0.36
			blade = 0.53
			if kind=="staff" or kind=="bow":
				blade = -1.35
			upper += -2.22*wind-1.66*strike+0.12*follow-0.68*guard
			bend += -0.63*wind+0.02*strike-0.88*guard
			out += 0.53*wind-0.12*strike+0.17*guard
			yaw += -0.40*wind+0.36*strike+0.80*follow+1.08*guard
			blade = lerpf(blade,-2.32,wind)
			blade = lerpf(blade,(0.22 if chop else -0.08)+0.35*follow,strike)
			blade = lerpf(blade,-1.55,guard)
			if kind=="bow":
				blade = -1.52
				upper = lerpf(upper,-1.50,attack)
				bend = lerpf(bend,-0.08,attack)
				yaw = lerpf(yaw,0.23,attack)
				out = lerpf(out,0.01,attack)
		else:
			upper += -0.54*wind+0.46*strike-0.88*guard
			bend += -0.56*wind-1.20*guard
			out += 0.25*attack+0.44*guard
			yaw += -0.8*guard
			if kind=="bow":
				upper = lerpf(upper,-0.58,attack)
				bend = lerpf(bend,-1.38,attack)
				yaw = lerpf(yaw,-0.83,attack)
		upper += 0.39*flinch-0.54*recoil-0.6*roll+0.64*tuck
		bend -= 1.46*roll
		out += 0.55*flinch+0.9*fall
		if duck>0:
			upper = lerpf(upper,-0.67-0.69*strike,duck)
			bend = lerpf(bend,-1.34+0.8*strike,duck)
			out += 0.22*duck
			blade = lerpf(blade,-0.85,duck)
		if i==0 and fish:
			upper = 0.0
			bend = -1.63
			out = 0.044
			yaw = 0.285
			blade = -1.1
		_shoulders[i].rotation = Vector3(upper,yaw,out*side)
		_elbows[i].rotation = Vector3(bend,0,0)
		_hands[i].rotation = Vector3((blade-upper-bend) if i==0 else 0.0,0,0)
		if swim:
			var stroke := time*4.3
			var pull := 0.5+0.5*sin(stroke)
			_root.position.y = 0.41+0.034*cos(stroke)
			_body.rotation = Vector3(0.29+0.32*move+0.051*cos(stroke),0,0.037*sin(stroke))
			_head.rotation.x = -_body.rotation.x-0.30
			_cape.rotation.x = 0.75+0.051*cos(stroke)-0.21*move
			_scarf.rotation.y = 0.53+0.12*sin(stroke)
			_shoulders[i].rotation = Vector3(-0.27-pull*move*0.7,-side*(pull*move*1.18),side*(0.87+0.39*cos(stroke)))
			_elbows[i].rotation = Vector3(-0.35-0.25*pull,0,-side*0.17)
			_hands[i].rotation = Vector3.ZERO
			# Opposite flutter kicks break the surface on each upstroke.
			var kick := side*sin(time*10.0)*lerpf(0.08,0.23,move)
			_thighs[i].rotation.x = lerpf(0.91,1.42,move)+kick
			_knees[i].rotation.x = 0.29+0.11*side*sin(time*10.0-0.9)
			_feet[i].rotation = Vector3(1.35-0.12*side*cos(gait),0,0)
	if cutting:
		_blade_line(t,heavy,drop,drive*(1.0-duck))
	if is_instance_valid(_offhand) and _offhand.visible:WeaponForms.pair(self,true)
	if kind not in ["sword","axe"]:
		WeaponForms.apply(self,kind,action,t,guard)
	if _meal.visible:
		_meal.present(t,_head.transform*Vector3(0,-0.094,0.124),_reach_food)
	_travel = action in ["idle","walk"] and guard<=0.0 and duck<=0.0
	_travel_heave = heave
	_travel_breath = breath
	var neutral := _head.basis
	expression.pose(_head as MeshInstance3D,time,action,_exertion.still,_detailed,t,_meal.style==Food.Style.DRINK,_meal.jaw(t) if action=="eat" else -1.)
	_travel_expression = (neutral.transposed()*_head.basis).orthonormalized()
	_exertion.draw_beads(_body,_head.transform,_shoulders,_elbows,_appearance,_detailed,action)

# The ground plane remains the actor's origin. Only the skeleton jumps, so
# its contact shadow, attack hitboxes and movement sweep never leave the floor.
func trail_pose(time: float, speed: float, dive: float, run: float, leap: float, still: bool) -> void:
	if not is_instance_valid(_root): return
	if _travel and leap<0 and dive<=0.0:
		_gait.advance(time,transform,_width,still)
		_gait.apply(self,time,_travel_breath,_travel_heave,still,_threat)
		if not _threat:
			# Keep a single visible weapon. Cancel the wrist transform so
			# the back socket follows the torso until the next combat pose.
			var arm := _shoulders[0].transform*_elbows[0].transform*_hands[0].transform
			_weapon.transform = arm.inverse()*_back_carry(_weapon_name)
			var palm := _hands[0] as MeshInstance3D
			if palm.get_blend_shape_count()>0:
				palm.set_blend_shape_value(0,1.0-0.46*_gait.run*_gait.drive)
			WeaponForms.pair(self,true)
		elif _weapon_name not in ["sword","axe"]:
			WeaponForms.apply(self,_weapon_name,"walk",0.,0.)
		if _exertion.heat>0.24:
			_exertion.draw_beads(_body,_head.transform,_shoulders,_elbows,_appearance,_detailed,"walk")
		return
	_gait.reset()
	if leap>=0:
		var flight := clampf((leap-0.12)/0.74,0,1)
		var lift := 4.0*flight*(1.0-flight)
		var spring := sin(PI*clampf(leap/0.12,0,1))+sin(PI*clampf((leap-0.86)/0.14,0,1))
		_root.position.y += (0.43 if still else 0.84)*lift
		_root.position.y -= (0.035 if still else 0.093)*spring
		_body.rotation.x += spring*0.21
		_cape.rotation.x += lift*(0.82-0.45*flight)
		for i: int in 2:
			var side := -1.0 if i==0 else 1.0
			_shoulders[i].rotation.z += side*lift*0.65
			_elbows[i].rotation.x -= 0.47*lift
			if lift<0.0001:
				_stance(i,-0.04*side,0,0,side)
			_thighs[i].rotation.x -= lift*(0.46 if i==0 else 0.17)
			_knees[i].rotation.x += 0.6*lift
		return
	if run>0.0:
		var load := run*speed
		_body.rotation.x += load*0.138
		_head.rotation.x -= load*0.09
		_cape.rotation.x += load*0.26
		_scarf.rotation.y -= load*0.28
		for i: int in 2:
			_elbows[i].rotation.x -= load*0.30
	if dive<=0.0: return
	_weapon.hide()
	# Reach forward from the elbows and alternate the opposite knee with
	# the pulling hand. Hips stay low, head lifted clear of the ground.
	var cycle := sin(time*5.25)*speed
	var weight := smoothstep(0,1,dive)
	_root.position = _root.position.lerp(Vector3(0.032*cycle,0.205+0.008*absf(cycle),-0.092),weight)
	_root.position.y += 0.162*sin(PI*weight)
	_root.rotation.x = 1.49*weight
	_body.rotation = _body.rotation.lerp(Vector3(-0.13,0.09*cycle,0.062*cycle),weight)
	_head.rotation = _head.rotation.lerp(Vector3(-0.92,-0.08*cycle,0.0),weight)
	_cape.rotation = _cape.rotation.lerp(Vector3(0.22,0.0,0.026*cycle),weight)
	_scarf.rotation = _scarf.rotation.lerp(Vector3(0.13,-0.07,0.08*cycle),weight)
	for i: int in 2:
		var side := -1.0 if i==0 else 1.0
		var pull := side*cycle
		var drive := maxf(0.0,-pull)
		# Solve relative to the ground first. Interpolating the joint angles
		# alone swings the toes underneath the floor as the pelvis pitches.
		var reach := lerpf(0.08,-0.798+0.058*drive,weight+0.066*side*sin(PI*weight))
		var lift := 0.075*weight+0.069*sin(PI*weight)
		_stance(i,reach,lift,2.64*weight,side)
		_thighs[i].rotation.x -= _root.rotation.x
		_thighs[i].rotation.z += side*weight*(0.135+drive*0.39)
		_knees[i].rotation.z = -side*0.39*weight*drive
		_feet[i].rotation.y = -0.24*side*weight
		_shoulders[i].rotation = _shoulders[i].rotation.lerp(Vector3(-2.30+0.26*pull,0.1*side,0.55*side),weight)
		_elbows[i].rotation = _elbows[i].rotation.lerp(Vector3(-0.93-0.56*pull,-side*0.16,-0.95*side),weight)
		_hands[i].rotation = _hands[i].rotation.lerp(Vector3(0.11,0,0.21*side),weight)
