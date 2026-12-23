extends SubViewport
## A duel is fought along the raised causeway. Simulation x is distance along
## its centre line, simulation y is jump height, and z is visual spacing only.
const State = preload("res://core/state.gd")
const Patterns = preload("res://arena/patterns.gd")
const Appearance = preload("res://actors/appearance.gd")
const Pilgrim = preload("res://pilgrimage3d/hero.gd")
const Creature = preload("res://pilgrimage3d/arena_foes.gd")
const Scenery = preload("res://pilgrimage3d/arena_scenery.gd")
const Effects = preload("res://pilgrimage3d/arena_effects.gd")
const Overlay = preload("res://pilgrimage3d/arena_overlay.gd")
const UNIT := 22.0
const EYE := Vector3(0.35,0.74,1.0)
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
var _rival_phase := 0.0
var _weapon := ""
var _last_time := -1.0
var _last_reduced := false
var _center := Vector3.ZERO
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
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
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
	hero.configure(_appearance,false)
	if encounter in HUMANS:
		foe = Pilgrim.new()
		add_child(foe)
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
	if a.time == _last_time and _last_reduced==reduced and _weapon==s.weapon:
		# No combat tick since the previous draw. Keep the last texture while
		# paused without rebuilding every effect or rendering duplicate frames.
		var look := Appearance.from_state(s)
		if look==_appearance:
			return
		_appearance = look
		hero.configure(look,false)
		_weapon = ""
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
	_turn(hero,atan2(EYE.x,EYE.z)+facing*1.22,dt)
	hero.pose(time,speed,action,phase)

func _animate_foe(a: Dictionary, time: float, phase: float, hit: float, reduced: bool, dt: float) -> void:
	var angle := atan2(EYE.x,EYE.z)+float(a.face_boss)*(1.18 if encounter in HUMANS else 0.91)
	_turn(foe,angle,dt)
	if encounter in HUMANS:
		var motion := "idle"
		var speed := 0.0
		var pose := 0.0
		# Do not hide a committed strike behind hit-reaction animation.
		if a.state=="death" or (a.state=="shift" and a.round_label=="Round won"):
			motion = "death"
			pose = phase
		elif a.stunned>0 or (hit>0.43 and a.state not in ["tell","strike"]):
			motion = "hit"
			pose = clampf((1.0-hit)/0.57,0.0,1.0)
		elif a.state=="tell":
			motion = "attack"
			pose = 0.37*smoothstep(0,0.54,phase)+0.18*smoothstep(0.83,1,phase)
		elif a.state=="strike":
			motion = "attack"
			pose = lerpf(0.55,0.82,phase)
		elif a.state=="rest" and a.span-a.until<0.24 and a.counter<=0:
			motion = "attack"
			pose = 0.82+0.18*clampf((a.span-a.until)/0.24,0.0,1.0)
		elif a.boss_step:
			motion = "walk"
			speed = 1.0
		elif a.state in ["ready","close"]:
			motion = "guard"
			pose = 1.0
		_rival_phase = pose if motion=="attack" else 0.0
		var opponent := foe as Pilgrim
		opponent.set_exertion(100,100,true,dt,reduced,opponent.get_instance_id())
		opponent.set_strike_kind("heavy" if encounter in ["grimm","herald"] or a.move in ["overhead","highcut"] else "quick")
		opponent.pose(time,speed,motion,pose)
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

func _follow(a: Dictionary, reduced: bool, dt: float) -> void:
	var aspect := float(size.x)/size.y
	var right := Vector3.UP.cross(EYE).normalized()
	var up := EYE.normalized().cross(right)
	var head := float(Patterns.FOES[encounter][4])/UNIT
	var boss_width := float(Patterns.FOES[encounter][3])/UNIT
	var left := minf(hero.position.dot(right)-0.85,foe.position.dot(right)-boss_width*0.60)
	var end := maxf(hero.position.dot(right)+0.85,foe.position.dot(right)+boss_width*0.60)
	var top := maxf((hero.position+Vector3.UP*1.98).dot(up),(foe.position+Vector3.UP*head).dot(up))
	var bottom := minf((hero.position*Vector3(1,0,1)).dot(up),(foe.position*Vector3(1,0,1)).dot(up))
	# Approach on wide framing, then let the final exchanges fill the screen.
	# Leave the cue and both overhead meters clear. At close range the
	# fighters occupy more of the frame without pushing a jump offscreen.
	var floor_span := 4.42 if a.duel else 6.22
	# The outer curls reach well past the Kraken's damageable body.
	# Preserve space for them without enlarging its hit box or the cue.
	if encounter=="kraken":
		floor_span = 9.55
	var target := maxf(floor_span,maxf((end-left+1.85)/(aspect*0.86),(top-bottom+1.13)/0.64))
	var snap := _last_time<0.0 or dt>0.1
	var mix := 1.0 if snap else 1.0-exp(-8.0*dt)
	var framing := 1.0 if snap else 1.0-exp(-dt*(14.0 if target>camera.size else 4.8))
	camera.size = maxf(target*0.94,lerpf(camera.size,target,framing))
	var midpoint := Vector3((hero.position.x+foe.position.x)*0.5,0,0)
	midpoint.y = ((top+bottom)*0.5-midpoint.dot(up))/up.y
	_center = _center.lerp(midpoint,mix)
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
	camera.position = _center+shift+EYE.normalized()*42.0
	camera.look_at(_center+shift,Vector3.UP)

func composite(canvas: CanvasItem, s: State, viewport_size: Vector2, reduced: bool, factor: float, keys: Dictionary) -> void:
	canvas.draw_texture_rect(get_texture(),Rect2(Vector2.ZERO,viewport_size),false)
	overlay.paint(canvas,s,viewport_size,reduced,factor,keys,camera,hero.position,foe.position)
