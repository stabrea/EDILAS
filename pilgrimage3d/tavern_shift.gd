extends RefCounted
## Staff react to seats and receipts. Nothing here owns stock, time or wages.
const State = preload("res://core/state.gd")
const Figure = preload("res://pilgrimage3d/figures.gd")
const Ink = preload("res://pilgrimage3d/figure_mesh.gd")
const Tools = preload("res://pilgrimage3d/job_tools.gd")
const Seats = preload("res://view/habitation.gd")
const POST := Vector2(-2.27,-1.8)
const LIFT := 0.62
const PACE := 2.1
const LOWER := 0.78
const SCRUB := 2.8
const TRAY := Vector3(0,1.12,0.395)
const PICKUP := Vector3(0,1.0,0.54)
const DROP := Vector3(0,0.785,0.58)
static var _loaf: ArrayMesh
static var _plate: ArrayMesh
var _guest := ""
var _x := 0
var _path: Curve2D
var _arrive := 0.0
var _time := 0.0
var _back := false
var _delivered := false
var _placed := {}
var _dirty := 0
var _covers := -1
var _washing := 0.0

func draw(s: State, staff: String, tables: Dictionary, visits: Dictionary, dt: float,
		quiet: bool, person: Callable, bodies: Dictionary) -> void:
	var inn: Dictionary = s.social.get("inn",{})
	if inn.is_empty(): return
	var covers: int = inn.today.covers
	if staff=="server":
		_serve(s,tables,visits,dt,quiet,person,bodies)
	elif staff=="cleaner":
		# Hiring Ada clears any backlog. After that she gets one plate per sale.
		var count := _dirty+maxi(0,covers-_covers) if _covers>=0 else 0
		_washing = 0.0 if quiet else maxf(0.0,_washing+SCRUB*count-dt)
		_clean(s,person,bodies)
	else:
		_guest = ""
		_placed.clear()
		_washing = 0.0
	_dirty = inn.dirty
	_covers = covers

func _start(id: String, x: int) -> void:
	_guest = id
	_x = x
	_time = 0.0
	_back = false
	_delivered = false
	_path = Curve2D.new()
	_path.add_point(POST)
	# Round the end of the solid counter, then use the gap between chairs.
	if x<0:
		_path.add_point(Vector2(-3.14,-1.2),Vector2(0,-0.46),Vector2(0,0.92))
		_path.add_point(Vector2(-2.08,0.42),Vector2(0,-0.71),Vector2(0,0.42))
	else:
		_path.add_point(Vector2(2.6,-1.88),Vector2(-0.55,0),Vector2(0.94,0))
		_path.add_point(Vector2(3.67,-0.24),Vector2(-0.21,-0.83),Vector2(0.24,0.59))
		_path.add_point(Vector2(x+0.92,0.61),Vector2(0,-0.52),Vector2(0,0.46))
	_path.add_point(Vector2(x+0.92,2.2))
	_arrive = LIFT+_path.get_baked_length()/PACE

func _spot(time: float) -> Vector2:
	return _path.sample_baked(clampf((time-LIFT)*PACE,0.0,_path.get_baked_length()))

func _serve(s: State, tables: Dictionary, visits: Dictionary, dt: float, quiet: bool,
		person: Callable, bodies: Dictionary) -> void:
	for seat: Vector2i in Seats.SEATS:
		var id: String = tables.get(seat.x,"")
		if _placed.get(seat.x)!=id: _placed.erase(seat.x)
		if not id.begins_with("patron") or _placed.has(seat.x): continue
		if quiet:
			_placed[seat.x] = id
		elif _guest.is_empty():
			_start(id,seat.x)
	if quiet: _guest = ""
	var p := POST
	var walking := false
	if not _guest.is_empty():
		# A refused or reassigned table does not receive the previous order.
		if tables.get(_x)!=_guest: _back = true
		var next := maxf(0.0,_time+(-dt if _back else dt))
		var target := _spot(next)
		p = _spot(_time)
		# Yield the aisle to a player or an arriving guest.
		var blocked := _blocks(p,target,s.pos)
		for id: String in tables.values():
			if bodies.has(id) and _blocks(p,target,bodies[id].pos): blocked = true
		if not blocked:
			_time = next
			walking = not target.is_equal_approx(p)
			p = target
		if _back:
			if _time<=0.0: _guest = ""
		elif _time>=_arrive+LOWER:
			_placed[_x] = _guest
			_delivered = true
			if _time>=_arrive+LOWER+0.32:
				_back = true
				_time = _arrive
	person.call(s,"server","server",p,"walk" if walking else "idle")
	if not bodies.has("server"): return
	var actor: Figure = bodies.server.actor
	var held := _prop(actor,"Bread",_bread())
	held.visible = _guest.is_empty() or not _delivered
	if _guest.is_empty():
		actor.rotation.y = 0.0
		held.position = PICKUP
	else:
		_present(actor,visits,bodies)
	for seat: Vector2i in Seats.SEATS:
		var side := _prop(actor,"Board%d"%seat.x,_loaf)
		side.visible = _placed.has(seat.x)
		if side.visible:
			var at := Vector3(seat.x+0.34,DROP.y,2.2)
			side.transform = actor.transform.affine_inverse()*Transform3D(Basis(Vector3.UP,-PI/2),at)

func _blocks(old: Vector2, target: Vector2, other: Vector2) -> bool:
	return target.distance_squared_to(other)<0.52 and target.distance_squared_to(other)<old.distance_squared_to(other)

func _present(actor: Figure, visits: Dictionary, bodies: Dictionary) -> void:
	var lift := smoothstep(0.16,LIFT,_time)
	var lower := smoothstep(0.18,LOWER,_time-_arrive)
	if _time<=LIFT:
		actor.rotation.y = lerp_angle(actor.rotation.y,0.0,1.0-lift if _back else 1.0)
	elif _time>=_arrive:
		actor.rotation.y = lerp_angle(actor.rotation.y,-PI/2,smoothstep(0.0,0.34,_time-_arrive))
		if visits.has(_guest) and bodies.has(_guest) and visits[_guest].step>=visits[_guest].end:
			var diner: Figure = bodies[_guest].actor
			# Acknowledge the server before taking a bite. Never displace a utensil.
			if not visits[_guest].dining:
				var nod := sin(PI*clampf((_time-_arrive)/(LOWER+0.32),0,1))
				diner._head.rotation.y += 0.71*nod
				diner._head.rotation.x += 0.18*nod
	if _delivered and _back: return
	var held: MeshInstance3D = actor.get_node("Bread")
	held.position = PICKUP.lerp(TRAY,lift).lerp(DROP,lower)
	# Ease out of the reach only once the board is supported by the table.
	var release := 1.0-smoothstep(0.0,0.16,_time)+smoothstep(0.0,0.31,_time-_arrive-LOWER)
	actor._body.rotation.x += (0.26*(1.0-lift)+0.56*lower)*(1.0-release)
	actor._head.rotation.x += (0.18+0.2*lower)*(1.0-release)
	var local := actor._body.transform.affine_inverse()
	for sign_x: int in [-1,1]:
		var grip := held.position+Vector3(sign_x*0.17,0.05,0)
		var wrist: Node3D = actor._joints.wrist_r if sign_x>0 else actor._joints.wrist_l
		var arm: Node3D = actor._joints.arm_r if sign_x>0 else actor._joints.arm_l
		var rest := arm.transform*wrist.transform*Figure.GRIP
		actor._reach((local*grip).lerp(rest,release),sign_x)

func _clean(s: State, person: Callable, bodies: Dictionary) -> void:
	person.call(s,"cleaner","cleaner",Vector2(2,-1.85),"idle")
	if not bodies.has("cleaner"): return
	var actor: Figure = bodies.cleaner.actor
	actor.rotation.y = 0.0
	if not _plate:
		var ink := Ink.new()
		ink.rod(Vector3.ZERO,Vector3.UP*0.035,0.12,0.182,"fcf1c8",14)
		ink.rod(Vector3.UP*0.035,Vector3.UP*0.043,0.153,0.153,"399093",14)
		_plate = ink.finish()
	var plate := _prop(actor,"Dish",_plate)
	var towel := _prop(actor,"Cloth",Tools.mesh("towel"))
	plate.visible = _washing>0
	towel.visible = plate.visible
	if not plate.visible: return
	var u := 1.0-fposmod(_washing,SCRUB)/SCRUB
	var lift := smoothstep(0.0,0.2,u)*(1.0-smoothstep(0.77,1.0,u))
	var rub := TAU*4.0*u
	plate.position = Vector3(-0.04,1.035+0.13*lift,0.425)
	plate.rotation.x = 0.55*lift
	towel.position = plate.transform*Vector3(0.061*cos(rub),0.158,0.054*sin(rub))
	towel.rotation = Vector3(plate.rotation.x,0.25*sin(rub),-0.2)
	actor._head.rotation.x = 0.38+0.06*sin(rub)
	actor._body.rotation.x = 0.16
	actor._reach(actor._body.transform.affine_inverse()*(plate.transform*Vector3(-0.169,0.02,0)),-1)
	actor._reach(actor._body.transform.affine_inverse()*towel.position)

func _prop(actor: Figure, label: String, mesh: ArrayMesh) -> MeshInstance3D:
	var prop := actor.get_node_or_null(label) as MeshInstance3D
	if not prop:
		prop = MeshInstance3D.new()
		prop.name = label
		prop.mesh = mesh
		prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		actor.add_child(prop)
	return prop

func _bread() -> ArrayMesh:
	if _loaf: return _loaf
	var ink := Ink.new()
	ink.rod(Vector3.ZERO,Vector3.UP*0.046,0.138,0.172,"874425",12)
	ink.rod(Vector3.UP*0.046,Vector3.UP*0.058,0.17,0.173,"f9bc55",12)
	ink.oval(Vector3(0,0.116,0.015),Vector3(0.142,0.083,0.092),"d7762e",10)
	for i: int in [-1,0,1]:
		ink.box(Vector3(i*0.053,0.196-0.01*absi(i),0.015),Vector3(0.018,0.008,0.086),"ffe09e",Vector3(0,-0.28,0))
	for i: int in [-1,0,1]:
		ink.oval(Vector3(i*0.064,0.09,-0.1),Vector3.ONE*0.042,"c03239",6,4)
	return ink.finish()
