extends RefCounted
## A visual cast only. The inn ledger alone determines orders, seats and payment.
const State = preload("res://core/state.gd")
const Seats = preload("res://view/habitation.gd")
const Grid = preload("res://view/grid.gd")
const Shift = preload("res://pilgrimage3d/tavern_shift.gd")
const CHAIR := Vector2(0,0.64)
const SPEED := 2.45
const SETTLE := 0.38
var _shift := Shift.new()
var _record := 0
var _visits: Dictionary = {}
var _last := -1.0
var _dt := 0.0
var _first := true

func reset() -> void:
	_record = 0
	_shift = Shift.new()
	_visits.clear()
	_last = -1.0

func advance(clock: float, quiet: bool) -> float:
	_first = _last<0.0 or clock<_last
	_dt = 0.0 if quiet or _first else clampf(clock-_last,0,0.1)
	_last = clock
	return _dt

func draw(field: Node2D, s: State, quiet: bool, person: Callable, bodies: Dictionary) -> void:
	if _first or _record!=s.get_instance_id():
		_record = s.get_instance_id()
		_visits.clear()
		_shift = Shift.new()
	var entries: Array[Grid.Entry] = []
	Seats.append_inn(s,field._grid,entries)
	var tables := {}
	var staff := ""
	for guest: Grid.Entry in entries:
		if guest.id.begins_with("patron") or guest.id=="wanderer":
			tables[guest.cell.x] = guest.id
		else:
			staff = guest.id
	var meals := {}
	for slot: int in field._diners:
		var meal: Dictionary = field._diners[slot]
		var x: int = Seats.SEATS[slot].x
		var id := "patron%d"%meal.patron
		if not tables.has(x) and not tables.values().has(id):
			tables[x] = id
			meals[id] = meal
	# End tables only. The story guest and Pip's third service table take priority.
	if s.minute>=420 and not tables.has(-5):
		tables[-5] = "local_florist"
	if s.minute>=1020 and not tables.has(5) and s.social.get("inn",{}).get("server","")!="server":
		tables[5] = "local_woodman"
	for x: int in tables:
		var id: String = tables[x]
		var visit: Dictionary = _visits.get(id,{})
		if visit.is_empty() or visit.x!=x:
			visit = _arrival(x,_first or meals.has(id) or id=="wanderer")
			_visits[id] = visit
		var meal: Dictionary = meals.get(id,{})
		visit.dining = not meal.is_empty()
		if quiet: visit.step = visit.end
		if visit.step<visit.end:
			visit.step = minf(visit.end,visit.step+_dt)
			# A quick service can be paid while its actor is still en route.
			if not meal.is_empty(): meal.age = 0.0
			if visit.step>=0.0:
				_walk(s,id,visit,person)
			continue
		var action := "sit"
		var phase := 0.0
		if not meal.is_empty():
			var sip: bool = meal.dish in ["ale","tonic","ember_cordial"]
			action = "drink" if sip else "eat"
			phase = fmod(meal.age/2.5,1.0)
		elif id.begins_with("local_"):
			var cycle := fmod(_last+(0.4 if x<0 else 1.23),10.0)
			if quiet or cycle<2.6:
				action = "drink" if x<0 else "eat"
				phase = cycle/2.6
			elif cycle>=4.1 and cycle<6.4:
				action = "eat" if x<0 else "drink"
				phase = (cycle-4.1)/2.3
		person.call(s,id,id,visit.seat,action,0.35 if quiet else phase)
	for id: String in _visits.keys():
		var visit: Dictionary = _visits[id]
		if tables.get(visit.x)==id: continue
		visit.step -= _dt
		if quiet or visit.step<=0.0 or tables.has(visit.x):
			_visits.erase(id)
		else:
			_walk(s,id,visit,person)

	_shift.draw(s,staff,tables,_visits,_dt,quiet,person,bodies)

# Follow the center aisle, then turn along the back of the chairs. Keep feet
# out of the solid lamps at (+/-2,4), the tables and the bar.
func _arrival(x: int, seated: bool) -> Dictionary:
	var side := signi(x)
	var seat := Vector2(x,2)-CHAIR
	var path := Curve2D.new()
	path.add_point(Vector2(side*0.33,5))
	path.add_point(Vector2(side*1.2,1),Vector2(0,0.7),Vector2(0,-0.55))
	path.add_point(Vector2(x-side*0.58,0.51),Vector2(-side*0.4,0),Vector2(side*0.46,0))
	path.add_point(seat,Vector2(0,-0.32))
	var end := path.get_baked_length()/SPEED+SETTLE
	# Two orders can be taken in the same frame. Let the first guest
	# clear the door before the next starts along the same side of the aisle.
	var step := end if seated else 0.0
	if not seated:
		for other: Dictionary in _visits.values():
			if signi(other.x)==side and other.x!=x:
				step = minf(step,other.step-0.47)
	return {"x":x,"seat":seat,"path":path,"step":step,"end":end}

func _walk(s: State, id: String, visit: Dictionary, person: Callable) -> void:
	var sit: float = (visit.step-visit.end+SETTLE)/SETTLE
	if sit>=0:
		person.call(s,id,id,visit.seat,"settle",sit)
		return
	var p: Vector2 = visit.path.sample_baked(visit.step*SPEED)
	if p.distance_to(s.pos)<0.65:
		var away := (p-s.pos).normalized()
		p = s.pos+(away if not away.is_zero_approx() else Vector2.LEFT)*0.65
	person.call(s,id,id,p,"walk")
