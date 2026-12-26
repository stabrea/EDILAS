extends SubViewport
## A duel is fought along the raised causeway. Simulation x is distance along
## its centre line, simulation y is jump height, and z is visual spacing only.
const State = preload("res://core/state.gd")
const Patterns = preload("res://arena/patterns.gd")
const Appearance = preload("res://actors/appearance.gd")
const Pilgrim = preload("res://pilgrimage3d/hero.gd")
const DuelMotion = preload("res://pilgrimage3d/duel_motion.gd")
const Creature = preload("res://pilgrimage3d/arena_foes.gd")
const Scenery = preload("res://pilgrimage3d/arena_scenery.gd")
const Effects = preload("res://pilgrimage3d/arena_effects.gd")
const Overlay = preload("res://pilgrimage3d/arena_overlay.gd")
const UNIT := 22.0
const LENS := 44.0
const HUMANS := {
	"marcus":{"body":2,"skin":4,"outfit":2,"cloak":1,"hair":0,"color":5,"beard":3,"pin":2,"hood":1},
	"grimm":{"body":2,"skin":2,"outfit":2,"cloak":0,"hair":4,"color":3,"beard":3,"pin":1,"accessory":2,"hood":1},
	"steel":{"body":2,"skin":5,"outfit":2,"cloak":3,"hair":1,"color":1,"beard":2,"pin":2,"accessory":3,"hood":1},
	"wanderer":{"body":1,"skin":1,"outfit":1,"cloak":2,"hair":3,"color":2,"pin":1,"accessory":1,"hood":2},
	"herald":{"body":2,"skin":5,"outfit":3,"cloak":3,"color":5,"hair":4,"pin":1,"accessory":3,"hood":1}
}

var encounter := ""
var camera := Camera3D.new()
var hero: Pilgrim
var foe: Node3D
var mirror: Creature
var floor_art: Scenery
var effects: Effects
var overlay: Overlay
var blade := preload("res://pilgrimage3d/blade_light.gd").new()
var ground_fx := preload("res://pilgrimage3d/arena_aftershock.gd").new()
var _lead_motion := DuelMotion.new()
var _rival_motion := DuelMotion.new()
var _rival_phase := 0.0
var _weapon := ""
var _last_time := -1.0
var _last_reduced := false
var _center := Vector3.ZERO
var _distance := 0.0
var _yaw := 0.0
var _appearance: Dictionary
var _crouch := 0.0
var _previous_hit := 0.0
var _previous_hurt := 0.0
var _previous_counter := 0.0
var _impact_at := -10.0
var _power := 0.0

func _init() -> void:
	own_world_3d = true
	render_target_update_mode = UPDATE_WHEN_VISIBLE
	transparent_bg = false
	handle_input_locally = false
	gui_disable_input = true
	positional_shadow_atlas_size = 0
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.fov = LENS
	msaa_3d = Viewport.MSAA_DISABLED if OS.has_feature("mobile") else Viewport.MSAA_2X
	camera.near = 0.15
	camera.far = 100
	add_child(camera)
	add_child(ground_fx)
	add_child(blade)

func configure(s: State) -> void:
	encounter = s.arena.id
	get_parent().visibility_changed.connect(_visibility)
	floor_art = Scenery.new()
	add_child(floor_art)
	floor_art.configure(encounter)
	camera.environment = floor_art.world_env
	camera.make_current()
	hero = Pilgrim.new()
	hero.battle_ready = true
	add_child(hero)
	_appearance = Appearance.from_state(s)
	hero.set_years(preload("res://community/household.gd").age(s))
	hero.set_armor(Pilgrim.armor_for(s))
	hero.configure(_appearance,false)
	if encounter in HUMANS:
		foe = Pilgrim.new()
		add_child(foe)
		(foe as Pilgrim).battle_ready = true
		(foe as Pilgrim).expression.blink_delay=1.22
		(foe as Pilgrim).configure(Appearance.normalize(HUMANS[encounter]),false)
		(foe as Pilgrim).equip("axe" if encounter=="grimm" else "sword")
		foe.scale = Vector3.ONE*(2.05 if encounter=="herald" else 1.035)
	else:
		foe = _monster()
	effects = Effects.new()
	add_child(effects)
	overlay = Overlay.new()

func _monster() -> Creature:
	var model := Creature.new()
	add_child(model)
	model.configure(encounter)
	return model

func _visibility() -> void:
	if not get_parent().is_visible_in_tree():
		render_target_update_mode = UPDATE_DISABLED
		queue_free()

static func point(value: Vector2, depth: float = 0.0) -> Vector3:
	return Vector3(value.x/UNIT,(Patterns.GROUND-value.y)/UNIT,depth)

static func attack_phase(a: Dictionary) -> float:
	# The sword passes through the target at 55% of its authored motion.
	# Move this instant onto the simulation's contact tick for every weapon.
	if not a.struck:
		return 0.55*clampf(a.t_action/maxf(a.windup,0.001),0.0,1.0)
	return 0.55+0.45*clampf((a.t_action-a.windup)/maxf(0.001,a.duration-a.windup),0.0,1.0)

static func enemy_phase(a: Dictionary) -> float:
	return clampf(1.0-float(a.until)/maxf(a.span,0.001),0.0,1.0)

func present(s: State, viewport_size: Vector2, reduced: bool) -> void:
	var a := s.arena
	var limit := 1344.0 if OS.has_feature("mobile") else 1856.0
	var pixels := Vector2i((viewport_size*minf(1.0,limit/viewport_size.x)).round())
	if size != pixels:
		size = pixels
		_last_time = -1.0
	if a.time < _last_time:
		_last_time = -1.0
	var armor := Pilgrim.armor_for(s)
	var changed := hero._armor!=armor
	hero.set_armor(armor)
	if a.time == _last_time and _last_reduced==reduced and _weapon==s.weapon:
		# No combat tick since the previous draw. Keep the last texture while
		# paused without rebuilding every effect or rendering duplicate frames.
		var look := Appearance.from_state(s)
		if look!=_appearance:
			_appearance = look
			hero.configure(look,false)
			_weapon = ""
		elif not changed:
			return
	render_target_update_mode = UPDATE_ONCE
	_last_reduced = reduced
	var dt := minf(0.12,maxf(0.0,float(a.time)-_last_time))
	var time: float = a.time
	if _weapon != s.weapon:
		_weapon = s.weapon
		hero.equip(_weapon)
	var phase := enemy_phase(a)
	var hit := clampf(float(a.hit)/0.34,0.0,1.0)
	var hero_phase := attack_phase(a) if a.action != "" else 0.0
	# Give feet separate depth during a dash-through. Never move a hit box.
	var depth := 0.19 + (0.68 if a.duel else 0.96)*(1.0-smoothstep(0.0,1.85,absf(a.x-a.bx)/UNIT))
	hero.position = point(Vector2(a.x,a.y),depth)
	foe.position = Vector3(a.bx/UNIT,a.lift/UNIT,-depth)
	hero.set_exertion(s.stamina,s.max_stamina,true,dt,reduced,s.get_instance_id())
	hero.set_strike_kind("drop" if a.plunge else "heavy" if a.action=="heavy" else "quick")
	_animate_player(a,time,hero_phase,dt)
	_animate_foe(a,time,phase,hit,reduced,dt)
	floor_art.sync_terrain(a)
	floor_art.animate(time,int(a.phase),reduced)
	_follow(a,reduced,dt)
	effects.refresh(s,hero.position,foe.position,hero_phase,phase,reduced)
	ground_fx.update_impact(a,hero.position,foe.position,reduced)
	blade.sync(s,hero,foe,hero_phase,_rival_phase,reduced)
	_last_time = time

func _turn(model: Node3D, angle: float, dt: float) -> void:
	model.rotation.y = angle if _last_time<0 else lerp_angle(model.rotation.y,angle,1.0-exp(-37*dt))

func _animate_player(a: Dictionary, time: float, phase: float, dt: float) -> void:
	var speed := clampf(absf(a.vx)/158.0,0.0,1.0) if a.moving else 0.0
	var action := "walk" if speed>0.06 else "idle"
	var facing: float = a.facing
	if a.dash>0.0:
		action = "dodge"
		phase = clampf(1.0-a.dash/0.235,0.0,1.0)
		facing = a.dash_dir
	elif a.hurt>0 and a.action!="heavy":
		action = "hit"
		phase = clampf(1.0-a.hurt/0.22,0.0,1.0)
	elif a.guard:
		action = "guard"
		phase = 1.0-clampf(a.parry/0.11,0.0,1.0)
	elif a.action!="":
		action = "attack"
		facing = a.aim
	elif not a.grounded:
		phase = clampf((a.vy+425.0)/850.0,0.0,1.0)
		speed = 0.0
		action = "jump"
	_crouch = move_toward(_crouch,1.0 if a.duck else 0.0,dt*11.0)
	hero.set_crouch(_crouch)
	_turn(hero,facing*PI*0.5,dt)
	hero.pose(time,speed,action,phase)
	_lead_motion.pose(hero,a,false,action,phase,_last_reduced)

func _animate_foe(a: Dictionary, time: float, phase: float, hit: float, reduced: bool, dt: float) -> void:
	var angle := float(a.face_boss)*(1.37 if encounter in HUMANS else 1.19)
	# A rush can end beyond the player. Complete the follow-through on
	# the committed line before squaring up for the next exchange.
	if encounter in HUMANS and a.state=="rest" and a.span-a.until>0.32 and absf(a.x-a.bx)>3.0:
		angle = signf(a.x-a.bx)*1.37
		_turn(foe,angle,dt*0.32)
	else:
		_turn(foe,angle,dt)
	if encounter in HUMANS:
		var motion := "idle"
		var speed := 0.0
		var pose := 0.0
		# Do not hide a committed strike behind hit-reaction animation.
		if a.state=="death" or (a.state=="shift" and a.round_label=="Round won"):
			motion = "death"
			pose = phase
		elif a.stunned>0:
			motion = "hit"
			pose = 0.33
		elif a.state in ["tell","strike"] or (a.state=="rest" and a.span-a.until<0.32 and a.move!=""):
			motion = "attack"
			pose = DuelMotion.rival_phase(a,phase)
		elif a.boss_step:
			motion = "walk"
			speed = 1.0
		_rival_phase = pose if motion=="attack" else 0.0
		var opponent := foe as Pilgrim
		opponent.set_exertion(100,100,true,dt,reduced,opponent.get_instance_id())
		opponent.set_strike_kind("heavy" if encounter in ["grimm","herald"] or a.move in ["overhead","anvil"] else "quick")
		opponent.pose(time,speed,motion,pose)
		_rival_motion.pose(opponent,a,true,motion,pose,reduced)
	else:
		var state: String = "stunned" if a.stunned>0 else a.state
		(foe as Creature).pose(time,state,phase,int(a.phase),hit,reduced)
		if Patterns.reflected(a):
			if not is_instance_valid(mirror):
				mirror = _monster()
				var mist := StandardMaterial3D.new()
				mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mist.albedo_color = Color("#9877dc42")
				mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				for piece: Node in mirror.find_children("*","MeshInstance3D",true,false):
					(piece as MeshInstance3D).material_override = mist
			mirror.show()
			mirror.position = Vector3(Patterns.WIDTH/UNIT-foe.position.x,foe.position.y,-0.7)
			mirror.rotation.y = -foe.rotation.y
			mirror.pose(time,state,phase,int(a.phase),0.0,reduced)
		elif is_instance_valid(mirror):
			mirror.hide()

func _framing_points(a: Dictionary) -> PackedVector3Array:
	# Frame the landing strip even in midair. Include the front edge of the
	# striped warning, the foe's marker and the actual escape route.
	var points := PackedVector3Array()
	var crown := float(Patterns.FOES[encounter][4])/UNIT+0.45
	var radius := float(Patterns.FOES[encounter][3])/UNIT*0.60
	for side: float in [-1.0,1.0]:
		points.append(hero.position+Vector3(side*0.62,2.12,0))
		points.append(Vector3(hero.position.x+side*1.1,0,1.15))
		points.append(foe.position+Vector3(side*radius,crown,0))
		points.append(Vector3(foe.position.x+side*radius,0,foe.position.z))
		if a.state in ["tell","strike"] and a.pocket>0:
			points.append(Vector3(a.pocket/UNIT+side*1.46,0,1.15))
	if a.state in ["tell","strike"] and not a.zones.is_empty() and Patterns.MOVES[a.move][1]=="bank":
		var bank: Rect2 = a.zones[0]
		var escape := bank.end.x/UNIT+1.0 if bank.position.x==0 else bank.position.x/UNIT-1.0
		points.append(Vector3(escape,0,1.15))
	return points

func _follow(a: Dictionary, reduced: bool, dt: float) -> void:
	# Follow the pilgrim's side of the exchange. Ease across the lane during
	# a pass, always keeping increasing simulation x to the right on screen.
	var snap := _last_time<0.0 or dt>0.1
	var gap := foe.position.x-hero.position.x
	var reach := smoothstep(4.5,14.0,absf(gap))
	var yaw := -signf(gap)*smoothstep(0.0,2.9,absf(gap))*lerpf(0.82,0.43,reach)
	if reduced:
		yaw *= 0.55
	_yaw = yaw if snap else move_toward(_yaw,yaw,minf(absf(yaw-_yaw)*(1.0-exp(-6.0*dt)),dt*1.8))
	var basis := Basis(Vector3.UP,_yaw)*Basis(Vector3.RIGHT,-0.27)
	var right := basis.x
	var up := basis.y
	var pivot := (hero.position+foe.position)*0.5
	# In camera coordinates nearest points need the most room. Solve the
	# four frustum edges separately, leaving the meters and cue unobstructed.
	var slope := tan(deg_to_rad(LENS)*0.5)*Vector2(0.86*size.x/size.y,0.60)
	var low := Vector2(INF,INF)
	var high := -low
	for point_3d: Vector3 in _framing_points(a):
		var local := (point_3d-pivot)*basis
		var offset := Vector2(local.x,local.y)
		low = low.min(offset-slope*local.z)
		high = high.max(offset+slope*local.z)
	var span := (high-low)/(2.0*slope)
	# Preserve room for the Kraken's curls beyond its damageable body.
	var minimum := 11.8 if encounter=="kraken" else (5.0 if a.duel else 7.0)
	var desired := maxf(minimum,maxf(span.x,span.y))
	_distance = desired if snap else maxf(desired,lerpf(_distance,desired,1.0-exp(-4.8*dt)))
	var aim := (high+low)*0.5
	var target := pivot+right*aim.x+up*aim.y
	_center = target if snap else _center.lerp(target,1.0-exp(-8.0*dt))
	# Clamp follow lag to the available margins, including on abrupt warps.
	var lag := (_center-pivot)*basis
	var focus := Vector2(lag.x,lag.y).clamp(high-slope*_distance,low+slope*_distance)
	_center = pivot+right*focus.x+up*focus.y
	var shift := Vector3.ZERO
	if a.hurt>_previous_hurt or a.counter>_previous_counter or a.hit>_previous_hit:
		_impact_at = a.time
		_power = 0.11 if a.action=="heavy" or a.counter>0 or a.hurt>0 else 0.045
	_previous_hurt = a.hurt
	_previous_counter = a.counter
	_previous_hit = a.hit
	# A directional kick decays once. The retreat is a fraction of the
	# initial displacement and never changes the simulation clock.
	var age: float = a.time-_impact_at
	if not reduced and age>=0 and age<0.16:
		var direction := -float(a.facing) if a.hurt>0 else float(a.facing)
		var kick:float = sin(age*43.0+0.46)*pow(1-age/0.16,2.0)
		shift = (right*direction+up*0.44)*_power*kick
	camera.transform = Transform3D(basis,_center+shift+basis.z*_distance)

func composite(canvas: CanvasItem, s: State, viewport_size: Vector2, reduced: bool, factor: float, keys: Dictionary) -> void:
	canvas.draw_texture_rect(get_texture(),Rect2(Vector2.ZERO,viewport_size),false)
	overlay.paint(canvas,s,viewport_size,reduced,factor,keys,camera,hero.position,foe.position)
