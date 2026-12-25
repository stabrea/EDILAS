extends Node3D
## Animation is driven by the live combat, locomotion, social and forage clocks.
const State = preload("res://core/state.gd")
const Stance = preload("res://journey/stance.gd")
const Hero = preload("res://pilgrimage3d/hero.gd")
const Figure = preload("res://pilgrimage3d/figures.gd")
const Appearance = preload("res://actors/appearance.gd")
const Swimming = preload("res://journey/swimming.gd")
const Seats = preload("res://view/habitation.gd")
const Jobs = preload("res://pilgrimage3d/job_actions.gd")
const Tavern = preload("res://pilgrimage3d/tavern_life.gd")
const Party = preload("res://community/party.gd")
var _tavern := Tavern.new()
var _stable := preload("res://pilgrimage3d/stable.gd").new()
var hero := Hero.new()
var _bodies := {}
var _clock := 0.0
var _dt := 0.0
var _epoch := 0
var _still := false
var _last := Vector2.INF
var _stride := 0.0
var _crawl := 0.0
var _low := 0.0
var _running := 0.0
var _gait_time := 0.0
var _water := 0.0
var _look := {}
var _shadow: QuadMesh

func _ready() -> void:
	_shadow = QuadMesh.new()
	_shadow.orientation = PlaneMesh.FACE_Y
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var shade := GradientTexture2D.new()
	shade.fill = GradientTexture2D.FILL_RADIAL
	shade.fill_from = Vector2(0.5,0.5)
	shade.fill_to = Vector2(1.0,0.5)
	shade.gradient = Gradient.new()
	shade.gradient.offsets = PackedFloat32Array([0,0.52,1])
	shade.gradient.colors = PackedColorArray([Color("#160e1a99"),Color("#1e192257"),Color("#1e172200")])
	material.albedo_texture = shade
	_shadow.material = material
	add_child(hero)
	add_child(_stable)
	_contact(hero)

func _contact(actor: Node3D) -> void:
	var base := MeshInstance3D.new()
	base.mesh = _shadow
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	base.scale = Vector3(1.25,1,0.95)
	base.position.y = 0.053
	actor.add_child(base)

func reset() -> void:
	_stable.reset()
	_tavern.reset()
	for body: Dictionary in _bodies.values(): body.actor.queue_free()
	_bodies.clear()
	_last = Vector2.INF
	_stride = 0.0
	_crawl = 0.0
	_low = 0.0
	_running = 0.0
	_gait_time = 0.0
	_water = 0.0

func sync(field: Node2D,s: State,dt: float,quiet: bool,wood: Dictionary) -> void:
	_epoch += 1
	_still = quiet
	_dt = dt
	_clock = 0.0 if quiet else s.elapsed
	_pilgrim(s,wood,quiet,field.angling)
	_stable.sync(s,dt,quiet,hero,field.kitchen_dt if field.yard_open else 0.0)
	var second := Party.second_id(s)
	for a: Dictionary in field._world.anchors:
		if a.kind != "npc" or a.id == s.companion or a.id==second: continue
		_person(s,a.id,a.art,Vector2(a.p))
	if not s.companion.is_empty() and s.battle.has("companion"):
		_person(s,"escort",s.companion,s.battle.companion)
	Party.draw(s,_person)
	if s.mode=="room" and s.place=="home":
		preload("res://pilgrimage3d/household.gd").draw(s,_clock,_still,_person,_bodies,field.kitchen_dt if field.family_open else 0.0,field.evening_open)
	if s.mode=="room" and s.place=="tavern":
		_dt = _tavern.advance(field._service_clock,quiet)
		_clock = 0.0 if quiet else field._service_clock
		_tavern.draw(field,s,quiet,_person,_bodies)
		_dt = dt
		_clock = 0.0 if quiet else s.elapsed
	if s.mode=="field":
		_workers(s,field._world)
	for mob: Dictionary in s.battle.get("mobs",[]):
		_person(s,"enemy:"+str(mob.id),mob.kind,mob.p,"",0.0,mob)
	for key: String in _bodies.keys():
		if _bodies[key].epoch != _epoch:
			_bodies[key].actor.queue_free()
			_bodies.erase(key)

func _workers(s: State,world: RefCounted) -> void:
	var sites: Dictionary = s.social.get("sites",{})
	for p: Vector2i in sites:
		if Vector2(p).distance_squared_to(s.pos)>300 or "flag" not in s.blocks.get(p,[]): continue
		var available := 0
		for name_id: String in sites[p].workers:
			var job := int(Seats.ROLES.get(sites[p].workers[name_id],0))
			while available<Seats.POSTS.size():
				var cell: Vector2i = p+Seats.POSTS[available]
				available += 1
				var tile: Dictionary = world.tile(cell)
				if tile.solid or tile.object != "" or (s.blocks.has(cell) and s.blocks[cell]!=["floor"]): continue
				_person(s,"worker:%s:%s"%[p,name_id],"worker%d"%job,cell)
				break

func _pilgrim(s: State,wood: Dictionary,quiet: bool,rod: RefCounted) -> void:
	hero.set_years(preload("res://community/household.gd").age(s))
	hero.expression.observe(s,quiet)
	var look := Appearance.from_state(s)
	if look != _look:
		hero.configure(look,false)
		_look = look
	hero.equip(s.weapon)
	var swimming := Swimming.active(s)
	hero.set_fins(Swimming.equipped(s))
	if not _last.is_finite() or _dt<=0:
		_water = 0.5 if swimming else 0.0
	else:
		_water = move_toward(_water,0.5 if swimming else 0.0,_dt*1.8)
	hero.position = Vector3(s.pos.x,-_water,s.pos.y)
	var b := s.battle
	var facing := s.facing
	var action := "idle"
	var phase := 0.0
	var eating := preload("res://journey/nutrition.gd").eat_phase(s)
	if s.hp<=0:
		action = "death"
		phase = 1.0
	elif b.hurt>0.0:
		action = "hit"
		phase = 1.0-clampf(b.hurt/0.2,0,1)
	elif b.roll>0:
		action = "dodge"
		facing = b.roll_dir
		phase = 1.0-clampf(b.roll/0.2,0,1)
	elif b.swing>0.0:
		action = "attack"
		hero.set_strike_kind("heavy" if b.get("heavy",false) else "quick")
		facing = b.direction
		if b.windup_total<=0.0:
			phase = 1.0-clampf(b.swing/maxf(0.01,b.swing_total),0,1)
		elif b.windup>0:
			phase = 0.55*(1.0-clampf(b.windup/b.windup_total,0,1))
		else:
			phase = 1.0-0.45*clampf(b.swing/maxf(0.01,b.swing_total-b.windup_total),0,1)
	elif wood.get("chopping",false):
		action = "chop"
		phase = wood.phase
		facing = wood.direction
	elif rod.active or rod.landing>0:
		action = "fish"
		facing = s.pos.direction_to(Vector2(rod.pool))
	elif swimming:
		action = "swim"
	elif eating>=0.0:
		action = "eat"
		phase = eating
		hero.set_meal(str(s.flags.get("last_meal_item","stew")))
	elif b.guard:
		action = "guard"
	elif b.moving:
		action = "walk"
	if _dt>0: _stride = move_toward(_stride,1.0 if b.moving else 0.0,_dt*10.0)
	var angle := atan2(facing.x,facing.y)
	var ease := 1.0 if not _last.is_finite() or action in ["attack","chop","dodge","guard","fish"] else 1.0-exp(-20*_dt)
	hero.rotation.y = lerp_angle(hero.rotation.y,angle,ease)
	_last = s.pos
	hero.set_exertion(s.stamina,s.max_stamina,bool(b.get("aggro",false)),_dt,quiet,s.get_instance_id())
	var mobile := action in ["idle","walk"]
	var mode := Stance.current(s) if mobile else "stand"
	var jump := Stance.jump_phase(s) if mode=="jump" else -1.0
	var blend := 1.0 if quiet or not mobile or jump>=0.0 else _dt
	_low = move_toward(_low,0.66 if mode in ["crouch","prone"] else 0.0,blend*4.1)
	_crawl = move_toward(_crawl,1.0 if mode=="prone" else 0.0,blend*2.88)
	_running = move_toward(_running,1.0 if mode=="sprint" else 0.0,blend*6.0)
	hero.set_crouch(_low)
	if jump>=0.0:
		action = "jump"
		phase = clampf((jump-0.12)/0.74,0.0,1.0)
	# Integrate the gait independently to avoid phase jumps when changing pace.
	var rate := 1.0+_running*(Stance.RUN-1.0)-_low*(0.44/0.66)
	_gait_time += _dt*rate
	var motion_time := _gait_time if _stride>0.0 or not quiet else 0.0
	hero.pose(motion_time,_stride if jump<0.0 else 0.0,action,phase)
	hero.trail_pose(s.elapsed if _stride>0.0 or not quiet else 0.0,_stride,_crawl,_running,jump,quiet)

func _person(s: State,key: String,id: String,p: Vector2,action: String = "",phase: float = 0.0,mob: Dictionary = {}) -> void:
	if p.distance_squared_to(s.pos)>290.0: return
	var enemy := not mob.is_empty()
	var body: Dictionary = _bodies.get(key,{})
	if body.is_empty() or body.id != id:
		if not body.is_empty(): body.actor.queue_free()
		var figure := Figure.new()
		add_child(figure)
		figure.configure(id,enemy,mob.get("name",""))
		_contact(figure)
		body = {"actor":figure,"id":id,"pos":p,"look":Vector2(0.3,1),"tell":false,"strike":0.0,"epoch":0}
		_bodies[key] = body
	var actor: Figure = body.actor
	var old: Vector2 = body.pos
	var face: Vector2 = body.look
	var moving := false
	var duty := Jobs.work(id,s.minute) if not enemy and key==id and action.is_empty() else ""
	if duty=="smith" and p!=Vector2(Jobs.Routes.garrett[0]):
		# No portable anvil while crossing between the lamp and the furnace.
		duty = "lamp"
	var moment := _clock if id=="garrett" or id=="eldric" else _clock+posmod(key.hash(),17)*0.18
	if not duty.is_empty() and not _still:
		p = Jobs.stand(id,p,s.pos,_clock,s.minute)
	if enemy:
		face = mob.dir
		moving = mob.moving
		if body.tell and mob.tell<=0 and mob.cd>0: body.strike = 0.2
		body.tell = mob.tell>0
		body.strike = maxf(0,body.strike-_dt)
		if mob.stun>0 or (mob.hurt>0 and mob.tell<=0):
			action = "hit"
			phase = 1.0-clampf(mob.hurt/0.16,0,1)
		elif mob.tell>0:
			action = "windup"
			phase = 1.0-clampf(mob.tell/maxf(mob.tell_total,0.01),0,1)
			if p!=Vector2(mob.target): face = p.direction_to(mob.target)
		elif body.strike>0:
			action = "attack"
			phase = 1.0-body.strike/0.20
		actor.scale = Vector3.ONE * (1.42 if mob.titan else 1.0)
	elif action=="walk":
		moving = true
		if body.epoch==0: face = Vector2.UP
		elif not old.is_equal_approx(p): face = old.direction_to(p)
	elif action in ["sit","eat","drink","settle"]:
		face = Vector2.DOWN
	else:
		if old.distance_to(p)<=1.46 and not _still:
			p = old.move_toward(p,_dt*1.65)
		moving = p.distance_to(old)>0.002 and not _still
		if moving:
			face = old.direction_to(p)
			# Portable props travel with the worker. The anvil stays at the forge.
			if duty=="smith": duty = ""
		elif not duty.is_empty() and p.distance_to(s.pos)>0.74:
			face = Jobs.facing(id,duty,moment)
		elif p.distance_to(s.pos)<2.6:
			duty = ""
			face = p.direction_to(s.pos)
		if p.distance_to(s.pos)<0.66:
			var away := (p-s.pos).normalized()
			p = s.pos+(away if not away.is_zero_approx() else Vector2.LEFT)*0.66
	if action.is_empty(): action = "walk" if moving else "idle"
	actor.position = Vector3(p.x,0,p.y)
	var ease := 1.0 if enemy or body.epoch==0 or _still or duty=="smith" else 1.0-exp(-12.0*_dt)
	actor.rotation.y = lerp_angle(actor.rotation.y,atan2(face.x,face.y),ease)
	body.pos = p
	body.look = face
	body.epoch = _epoch
	actor.pose(_clock+posmod(key.hash(),17)*0.18,1.0 if moving else 0.0,action,phase)
	if not enemy:
		actor.occupation(duty,moment,_still)
		if not duty.is_empty() and p.distance_squared_to(s.pos)<5.29:
			_greet(s,actor,body,p,key)
		elif p.distance_squared_to(s.pos)>7.29:
			body.greeting = -1.0

func _greet(s: State, actor: Figure, body: Dictionary, p: Vector2, id: String) -> void:
	# One glance per approach. A familiar friend or partner gets a longer nod,
	# with work and the simulation continuing independently of this gesture.
	if body.get("greeting",-1.0)<0.0:
		body.greeting = _clock
	if _still: return
	var age: float = _clock-body.greeting
	var known: bool = int(s.social.bonds.get(id,0))>=100
	var stop := 2.08 if known else 0.97
	if age>=stop: return
	var look := smoothstep(0.0,0.25,age)*(1.0-smoothstep(stop-0.3,stop,age))
	var relative := wrapf(atan2(s.pos.x-p.x,s.pos.y-p.y)-actor.rotation.y,-PI,PI)
	var nod := 0.205*sin(7.36*(age-0.28))*look if known and age>0.28 and age<1.135 else 0.0
	var head := actor._head
	head.rotation.y = lerpf(head.rotation.y,clampf(relative,-1.05,1.05),look)
	head.rotation.x = lerpf(head.rotation.x,-0.1,look)+nod
