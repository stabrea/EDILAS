extends Node3D
## Animation is driven by the live combat, locomotion, social and forage clocks.
const State = preload("res://core/state.gd")
const Stance = preload("res://journey/stance.gd")
const Hero = preload("res://pilgrimage3d/hero.gd")
const Day=preload("res://journey/haven_day.gd")
const MorningPose=preload("res://pilgrimage3d/morning_pose.gd")
const Loft=preload("res://pilgrimage3d/home_loft.gd")
const Figure = preload("res://pilgrimage3d/figures.gd")
const Appearance = preload("res://actors/appearance.gd")
const Swimming = preload("res://journey/swimming.gd")
const Seats = preload("res://view/habitation.gd")
const Jobs = preload("res://pilgrimage3d/job_actions.gd")
const Tavern = preload("res://pilgrimage3d/tavern_life.gd")
const Party = preload("res://community/party.gd")
const Road = preload("res://world/southbank.gd")
const Post = preload("res://community/porch_post.gd")
const FARM_ORIGIN := Vector2(Road.PLOTS.home-Road.OFFSET)
var hearth_sheathed := false
var hearth_combat := false
var _tavern := Tavern.new()
var _courier := preload("res://pilgrimage3d/firewood.gd").new()
var _stable := preload("res://pilgrimage3d/stable.gd").new()
var hero := Hero.new()
var _wounds := preload("res://pilgrimage3d/wound_feedback.gd").new()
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
var _linen:=false
var _portrait := false
var _shadow: QuadMesh
var mobile_lighting:=OS.has_feature("mobile")
# Only the nearby crowd needs sun silhouettes. Keep every contact
# disc and every resident's simulation, including those on the map.
func _crowd_shadows(body:Dictionary, actor:Node3D, meters:float)->void:
	var close:bool=meters<(8. if body.get("sunlit",true) else 6.75)
	if body.get("sunlit",true)==close:return
	if not body.has("casters"):
		body.casters=[]
		for m:GeometryInstance3D in actor.find_children("*","GeometryInstance3D",true,false):
			if m.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
				body.casters.append(m)
	body.sunlit=close
	for m:GeometryInstance3D in body.casters:
		if is_instance_valid(m):m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if close else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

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
	add_child(_courier)
	_contact(hero)

func _contact(actor: Node3D) -> void:
	var base := MeshInstance3D.new()
	base.mesh = _shadow
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	base.scale = Vector3(1.25,1,0.95)
	base.position.y = 0.053
	actor.add_child(base)

# Keep the same people and their current animation clocks. Only the
# coordinate frame changes at the threshold, not distance travelled.
func rebase_for_home(delta:Vector2) -> void:
	var shift:=Vector3(delta.x,0.,delta.y)
	if _last.is_finite():_last+=delta
	for body:Dictionary in _bodies.values():
		body.pos+=delta
		var actor:Figure=body.actor
		actor.position+=shift
		if actor.steps:actor.steps.rebase(shift)

func reset() -> void:
	_stable.reset()
	_courier.hide()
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
	var close := false
	if field.use_3d and is_instance_valid(field._scene) and is_instance_valid(field._scene.camera):
		var width: float = field._scene.camera.size
		close = width<5.0 if _portrait else width<4.45
	_pilgrim(s,wood,quiet,field.angling,close)
	_courier.sync(s,quiet,_shadow)
	# The mount waits beside the well during the paused two-handed pull.
	# Stow before the stable fits the saddle and reins, not after the rider
	# has moved to the rope. The saved choice to ride survives the scene.
	if field.water_route in ["water:well","story:water"] and preload("res://journey/waterworks.gd").near_well(s):
		hero._weapon.hide()
	_stable.sync(s,dt,quiet,hero,field.kitchen_dt if field.yard_open else 0.0)
	var second := Party.second_id(s)
	for a: Dictionary in field._world.anchors:
		if a.kind != "npc" or a.id == s.companion or a.id==second: continue
		_person(s,a.id,a.art,Vector2(a.p))
	# South Road is the same place through an open door. Use the original
	# scheduled anchor in outside coordinates and the same actor key.
	if s.mode=="room" and s.place=="home" and s.flags.get("southbank",false):
		var carrier:Dictionary=field._world.atlas.post_runner
		if not carrier.is_empty():
			_person(s,carrier.id,carrier.art,Vector2(carrier.p)-FARM_ORIGIN)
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

func _pilgrim(s: State,wood: Dictionary,quiet: bool,rod: RefCounted,close: bool=false) -> void:
	hero.set_years(preload("res://community/household.gd").age(s))
	hero.expression.observe(s,quiet)
	hero.set_armor(Hero.armor_for(s))
	var look := Appearance.from_state(s)
	var linen:=Day.linen(s)
	if linen:
		look.hood=1
		look.outfit=0
	if look != _look or _portrait!=close or linen!=_linen:
		_linen=linen
		_portrait=close
		hero.configure(look,close,linen)
		_look = look
	hero.equip(s.weapon)
	var swimming := Swimming.active(s)
	hero.set_fins(Swimming.equipped(s))
	if not _last.is_finite() or _dt<=0:
		_water = 0.5 if swimming else 0.0
	else:
		_water = move_toward(_water,0.5 if swimming else 0.0,_dt*1.8)
	hero.position = Vector3(s.pos.x,-_water,s.pos.y)
	if s.place=="home" and s.mode=="room" and s.flags.get("southbank",false):
		hero.position.y+=Loft.height(s.pos)
	var b := s.battle
	var facing := s.facing
	var action := "idle"
	var phase := 0.0
	var hand_free: bool = s.hp>0 and b.hurt<=0 and b.roll<=0 and b.swing<=0 and not b.guard and not swimming and not rod.active and rod.landing<=0 and not wood.get("chopping",false)
	var eating := hero.meal_phase(s,hand_free,quiet)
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
	# Exertion still depends on danger. A nearby enemy must not draw
	# the weapon for a player using the exploration controls.
	if hearth_sheathed:
		hero._threat=false
		hero._guard_time=-10.
	elif hearth_combat:
		hero._threat=true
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
	hero.expression.wake(minf(1.,Day.elapsed(s,"rise_at")/3.1) if Day.at_home(s) and not quiet else 1.)
	var focus:=Vector3.INF
	var nearest:=6.25
	if not quiet and action=="idle" and not Day.locked(s):
		for person:Dictionary in _bodies.values():
			var v:=Vector2(person.pos)-s.pos
			if v.length_squared()>.12 and v.length_squared()<nearest and v.normalized().dot(facing)>.36:
				nearest=v.length_squared()
				focus=Vector3(person.pos.x,1.54,person.pos.y)
	hero.expression.focus(focus)
	# Train translation moves the floor with us. Feeding that distance
	# into the walk solver makes a standing passenger run on the spot.
	if s.place=="skyline" and preload("res://world/transit.gd").moving(s):
		hero._gait.reset()
	hero.pose(motion_time,_stride if jump<0.0 else 0.0,action,phase)
	hero.trail_pose(s.elapsed if _stride>0.0 or not quiet else 0.0,_stride,_crawl,_running,jump,quiet)
	_wounds.sync(hero,s,_dt,quiet,mobile and mode=="stand" and not Day.locked(s))
	if hearth_sheathed and action in ["idle","walk","jump","hit","death","dodge"] and hero._weapon.visible:
		# The normal gait stows the sword already. Keep the socket attached
		# through a jump, crouch, injury reaction or changes of arm pose.
		var arm:Transform3D=hero._shoulders[0].transform*hero._elbows[0].transform*hero._hands[0].transform
		hero._weapon.transform=arm.affine_inverse()*hero._back_carry(hero._weapon_name)
	MorningPose.tread(hero,s)
	MorningPose.apply(hero,s,quiet)

func _person(s: State,key: String,id: String,p: Vector2,action: String = "",phase: float = 0.0,mob: Dictionary = {}) -> void:
	if p.distance_squared_to(s.pos)>290.0: return
	var enemy := not mob.is_empty()
	var body: Dictionary = _bodies.get(key,{})
	if body.is_empty() or body.id != id:
		if not body.is_empty(): body.actor.queue_free()
		var figure := Figure.new()
		add_child(figure)
		figure.configure(id,enemy,mob.get("name",""),not enemy)
		_contact(figure)
		body = {"actor":figure,"id":id,"pos":p,"look":Vector2(0.3,1),"tell":false,"strike":0.0,"epoch":0,"travel":0.0,"stride":0.0}
		_bodies[key] = body
	var actor: Figure = body.actor
	if mobile_lighting and not enemy:_crowd_shadows(body,actor,p.distance_to(s.pos))
	var old: Vector2 = body.pos
	var face: Vector2 = body.look
	var moving := false
	var duty := Jobs.work(id,s.minute) if not enemy and key==id and action.is_empty() else ""
	if key==Post.ID:
		duty="market" if s.minute>=Post.DEPART and s.minute<Post.LAST else "lamp"
	elif key.begins_with("vendor_"):
		duty=preload("res://community/northgate.gd").role(int(key.get_slice("_",1)),s.minute,s)
	elif key.begins_with("neighbor_"):
		duty=preload("res://community/northgate.gd").neighbor_role(int(key.get_slice("_",1)),s.minute,s)
	if not duty.is_empty():duty=preload("res://community/rain_shelter.gd").duty(s,key,duty)
	if not duty.is_empty() and preload("res://community/voices.gd").resting(s,key):
		duty=""
	if duty=="smith" and p!=Vector2(Jobs.Routes.garrett[0]):
		# No portable anvil while crossing between the lamp and the furnace.
		duty = "lamp"
	var moment := _clock if id=="garrett" or id=="eldric" else _clock+posmod(key.hash(),17)*0.18
	if not duty.is_empty() and not _still:
		p = Jobs.stand(id,p,s.pos,_clock,s.minute)
	if enemy:
		face = mob.dir
		moving = mob.moving
		# A cancelled lane has no contact pose, even during cooldown.
		if mob.radius<=0. or (body.get("engaged",false) and not mob.active):
			body.strike = 0.
		elif body.tell and mob.tell<=0 and mob.cd>0:
			body.strike = 0.2
		body.engaged = mob.active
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
		var size := 1.42 if mob.titan else 1.0
		if actor._joints.has("jaw"):
			# Use the resolved displacement, including flanking and wall slides.
			# Hits, lunges and corrected positions are not walking distance.
			var distance := old.distance_to(p)
			var discontinuity:bool = body.epoch==0 or _dt>.1 or distance>.65 or not is_equal_approx(actor.scale.z,size)
			# A redraw at the same simulation instant holds even a raised paw.
			var repeat_pose:bool = _dt==0. and distance==0. and body.stride>0.
			moving = moving and not discontinuity and (distance>0. or repeat_pose) \
				and mob.root<=0. and mob.stun<=0. and action.is_empty()
			if discontinuity or (not moving and distance>0.) or action in ["attack","windup"]:
				body.travel = 0.
			elif moving and distance>0.:
				body.travel += distance/size
				face = old.direction_to(p)
			elif body.travel>0.:
				# A pin lowers the raised paws without rotating the planted pair.
				face = body.look
			body.stride = 1. if moving else 0.
		actor.scale = Vector3.ONE * size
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
			if away.is_zero_approx(): away = Vector2.LEFT
			# Yield along the open street when a counter blocks the direct sidestep.
			for angle: float in [0.,-PI/4,PI/4,-PI/2,PI/2,PI]:
				var aside := s.pos+away.rotated(angle)*.66
				if not s.blocked(Vector2i(aside.round())):
					p = aside
					break
	if action.is_empty(): action = "walk" if moving else "idle"
	actor.position = Vector3(p.x,0,p.y)
	if s.place=="home" and s.mode=="room" and s.flags.get("southbank",false):
		actor.position.y=Loft.height(p)
	var ease := 1.0 if enemy or body.epoch==0 or _still or duty=="smith" else 1.0-exp(-12.0*_dt)
	actor.rotation.y = lerp_angle(actor.rotation.y,atan2(face.x,face.y),ease)
	body.pos = p
	body.look = face
	body.epoch = _epoch
	var pace := 1.0 if moving else 0.0
	if not enemy:
		var distance := p.distance_to(old)
		if _still or distance>1.46 or action in ["sit","settle","eat","drink"]:
			body.stride = 0.0
		elif _dt>0:
			if moving: body.travel = fposmod(body.travel+distance,Figure.Stride.CYCLE)
			body.stride = move_toward(body.stride,pace,_dt*8.)
		pace = body.stride
	var beat:=_clock+posmod(key.hash(),17)*0.18
	if enemy:
		Figure.Monsters.field_pose(actor,mob,beat,pace,action,phase,_still,body.travel)
	else:
		actor.face_target = hero._head.global_position if is_instance_valid(hero._head) and hero.is_inside_tree() and not _still and p.distance_squared_to(s.pos)<5.29 and not moving else Vector3.INF
		actor.face_still = _still
		# Keep each heel in world space while the upper body turns. Reset
		# on discontinuities instead of stretching a leg to a previous post.
		var street:=(s.mode=="field" or key==Post.ID) and not _still and action in ["idle","walk"]
		if not street or _dt>.1 or p.distance_to(old)>.23:
			actor.steps=null
		elif _dt>0.:
			if not actor.steps:actor.steps=Figure.Steps.new()
			actor.steps.advance(actor,p-old,_dt)
		var stride_distance:float=actor.steps.cycle*Figure.Stride.CYCLE if actor.steps else body.travel
		actor.pose(beat,pace,action,phase,stride_distance)
	if not enemy:
		if duty=="smith" and id=="garrett":
			const ForgeTrade = preload("res://community/forge_trade.gd")
			actor.occupation(duty,ForgeTrade.clock(s),_still)
			actor.work.smith.completed.visible = ForgeTrade.on_tray(s)
		else:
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
