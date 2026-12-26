extends RefCounted
## Mechanical tableaux read the session. Only the interaction model changes a puzzle.
const State = preload("res://core/state.gd")
const Axis = preload("res://world/dungeon_axis.gd")
const Puzzles = preload("res://world/puzzles.gd")
const Combat = preload("res://combat/combat.gd")
const Drive = preload("res://pilgrimage3d/dungeon_drive.gd")
const Foundry = preload("res://pilgrimage3d/dungeon_fittings.gd")
const Mouth = preload("res://pilgrimage3d/dungeon_entrances.gd")
const OUTSIDE := ["dungeon","gate","ruin","rift","shadow"]
const ROCK := Color("#565566")
const SLATE := Color("#272733")
const EDGE := Color("#898193")
const BRASS := Color("#d3974c")
const COPPER := Color("#985b36")
const WOOD := Color("#844734")
const IRON := Color("#314353")
const INLAY := Color("#fff0ad")
const STREAM := Color("#4fd6d7")
const TEAL := Color("#7ef6d2")
const COAL := Color("#fe7647")
static var _puzzle := Puzzles.new()
static var _combat := Combat.new()

static func dressing(world: RefCounted, s: State) -> Node3D:
	return preload("res://pilgrimage3d/dungeon_dressing.gd").build(world,s)

static func make(anchor: Dictionary, s: State, rooms: Axis.Rooms = null) -> Node3D:
	var kind: String = anchor.kind
	var root: Node3D = Drive.new() if kind in ["shrine","mine_station"] else Node3D.new()
	if kind in OUTSIDE:
		# Local +Z runs out through the opening onto the generated road.
		var outward:Vector2i = anchor.get("approach",Vector2i.DOWN)
		root.rotation.y = atan2(outward.x,outward.y)
		root.add_child(Mouth.make(anchor,s))
		return root
	if anchor.id == "shadow_exit":
		# The reflected crossroads always receive the player from +Z.
		root.add_child(Mouth.make({"kind":"shadow","id":"shadow_exit","region":5},s))
		return root
	root.rotation.y = PI*0.25
	var m := Foundry.new()
	match kind:
		"shrine":
			_shrine(root,m,s)
		"mine_station":
			_station(root,m,anchor)
			if anchor.id.begins_with("mine_valve_"):
				# The operating point stays on the walkable track. Set its
				# valve and drain on the shoulder, facing the open chamber.
				root.rotation.y = 0.0
				if anchor.id == "mine_valve_1":
					for part: Node3D in root.get_children():
						part.position += Vector3(-1.05,0,0.2)
		"exit","stairs":
			# The near edge (+Z) faces the incoming track. The exit chevrons
			# and the descent both point away from that edge, into the landing.
			if not rooms and s.mode == "dungeon":
				rooms = preload("res://world/strata.gd").new(s) if s.place == "strata" else Axis.Rooms.new(s)
			var direction := Axis.approach(anchor,rooms)
			root.rotation.y = atan2(direction.x,direction.y) if direction else 0.0
			_landing(root,m,kind=="exit")
		"treasure":
			_coffer(root,m)
		"ledger":
			_book(root,m)
		"spirit":
			_plinth(m)
			m.put(root,"Memorial")
			m.loft([[0.3,0.4,0.3,0,0],[0.85,0.21,0.21,0,0],[1.35,0.35,0.21,0,0],[1.5,0.17,0.18,0,0]],Color("#45909f"))
			m.ell(Vector3(0,1.66,0),Vector3(0.24,0.31,0.24),TEAL)
			m.ell(Vector3(0,1.59,0.14),Vector3(0.19,0.21,0.12),SLATE)
			for x: float in [-1.0,1.0]:
				m.ell(Vector3(x*0.075,1.62,0.255),Vector3(0.027,0.044,0.017),INLAY)
				m.tube([Vector3(0,1.34,0),Vector3(x*0.39,1.07,0.18),Vector3(x*0.53,1.29,0.27)],[0.12,0.1,0.046],STREAM)
			m.rim(Vector3(0,1.68,-0.12),0.45,0.017,INLAY,false,24)
			m.put(root,"Spirit",Vector3.ZERO,true)
	sync(root,anchor,s,Vector3.ZERO,0.0)
	return root

static func _plinth(m: Foundry) -> void:
	m.disc(0,0.0,0,0.58,0.09,SLATE,8)
	m.disc(0,0.09,0,0.51,0.16,ROCK,8)
	m.rim(Vector3(0,0.21,0),0.505,0.024,BRASS,true,8)
	m.disc(0,0.25,0,0.54,0.064,EDGE,8)
	m.disc(0,0.314,0,0.45,0.026,IRON)

static func _shrine(root: Node3D, m: Foundry, s: State) -> void:
	_plinth(m)
	for x: float in [-0.44,0.44]:
		m.beam(Vector3(x,0.96,-0.13),Vector3(0.13,1.34,0.2),WOOD)
		for y: float in [0.39,0.54,1.45,1.62]:
			m.beam(Vector3(x,y,-0.13),Vector3(0.17,0.065,0.235),BRASS)
		m.jewel(Vector3(x,1.72,-0.13),0.089,0.18,BRASS)
	m.beam(Vector3(0,1.5,-0.11),Vector3(1.18,0.143,0.21),COPPER)
	m.beam(Vector3(0,1.54,-0.11),Vector3(1.2,0.026,0.25),BRASS)
	m.rim(Vector3(0,1.68,-0.11),0.213,0.026,BRASS)
	var rule := _puzzle._rule(s)
	root.set_meta("rule",rule)
	match rule:
		0:
			# Counterweight basket, hanging chains, notched brass scale.
			m.beam(Vector3(-0.29,0.94,0.14),Vector3(0.13,1.04,0.08),IRON)
			for i in 9:
				var marked := i == _puzzle._goal(rule,_puzzle._number(s))
				m.beam(Vector3(-0.28,0.50+i*0.112,0.192),Vector3(0.21 if marked else 0.093,0.045 if marked else 0.016,0.04),INLAY if marked else BRASS)
			for x: float in [-0.104,0.324]:
				m.tube([Vector3(x,0.36,-0.03),Vector3(x,1.58,-0.03)],[0.025],IRON,6)
			m.beam(Vector3(0.445,0.96,-0.005),Vector3(0.062,1.04,0.094),SLATE)
			m.beam(Vector3(0.445,1.45,0.065),Vector3(0.055,0.42,0.057),IRON)
			m.put(root,"Balance")
			m.cog(0.205,12,BRASS,IRON,INLAY)
			m.put(root,"Drum",Vector3(0.11,1.59,0.114))
			m.cog(0.137,8,COPPER,IRON,INLAY)
			m.put(root,"Pinion",Vector3(0.452,1.59,0.114))
			for x: float in [-0.096,0.316]:
				m.tube([Vector3(x,-1,0.101),Vector3(x,0,0.101)],[0.017],COPPER,6)
			m.put(root,"Tether",Vector3(0,1.59,0))
			m.loft([[-0.1,0.092,0.092,0,0],[0.04,0.092,0.092,0,0],[0.085,0.048,0.048,0,0]],IRON,8)
			m.disc(0,-0.072,0,0.1,0.04,BRASS,8)
			m.put(root,"ReturnWeight",Vector3(0.445,1.37,0.075))
			m.beam(Vector3.ZERO,Vector3(0.46,0.18,0.4),IRON)
			for i in 4:
				m.beam(Vector3((i-1.5)*0.109,0,0.2),Vector3(0.101,0.16,0.024),WOOD.lightened(i*0.043))
			for x: float in [-0.21,0.21]:
				m.beam(Vector3(x,0,0),Vector3(0.045,0.21,0.48),BRASS)
				for y: float in [-0.055,0.055]:
					m.jewel(Vector3(x,y,0.244),0.025,0.025,IRON)
			for n in 3:
				m.ell(Vector3((n-1)*0.129,0.094,-0.024),Vector3(0.086,0.087,0.121),EDGE.darkened(0.11*n),Vector3.ZERO,6)
			m.beam(Vector3(-0.244,0,0.226),Vector3(0.32,0.042,0.042),INLAY)
			m.put(root,"Basket")
		1:
			for i in 3:
				var x := (i-1)*0.264
				m.tube([Vector3(x,0.4,0.05),Vector3(x,1.14,0.05),Vector3(x,1.14,0.3)],[0.082],COPPER,8)
				for h: float in [0.52,0.87,1.1]:
					m.disc(x,h,0.05,0.099,0.04,BRASS)
				m.rim(Vector3(x,1.14,0.32),0.097,0.022,BRASS)
			m.put(root,"Drains")
			for i in 3:
				m.disc(0,0,0,0.05,0.74,STREAM,6)
				m.put(root,"Stream%d"%i,Vector3((i-1)*0.264,0.36,0.32),true)
		3:
			_tanks(m)
			var goal := _puzzle._goal(rule,_puzzle._number(s))
			m.rim(Vector3(0.23,0.4+0.165*goal,0.075),0.211,0.015,INLAY,true)
			m.put(root,"Gauge")
			for i in 2:
				m.rim(Vector3.ZERO,0.147 if i==0 else 0.182,0.019,TEAL,true)
				m.put(root,"Float%d"%i,Vector3(-0.205 if i==0 else 0.23,0.404,0.075),true)
			_fluids(root,m)
		_:
			m.rim(Vector3(0,0.96,0.02),0.39,0.045,COPPER,false,18)
			for i in 8:
				var a := Vector2.from_angle(i*TAU/8.0)
				m.jewel(Vector3(0.39*a.x,0.96+0.39*a.y,0.02),0.047,0.076,BRASS)
			m.put(root,"Dial")
			m.jewel(Vector3.ZERO,0.15,0.265,[COAL,TEAL,INLAY,STREAM,Color("#ddc39a"),Color("#bf93ff")][rule])
			m.put(root,"Gem",Vector3(0,0.96,0.05),true)
	m.jewel(Vector3.ZERO,0.123,0.205,COAL)
	m.rim(Vector3.ZERO,0.213,0.015,INLAY,false,4)
	var crown_y := 1.94 if rule==0 else 1.68
	m.put(root,"Sealed",Vector3(0,crown_y,0.0),true)
	m.jewel(Vector3.ZERO,0.13,0.27,TEAL)
	m.rim(Vector3.ZERO,0.29,0.016,INLAY)
	m.put(root,"Awake",Vector3(0,crown_y,0.0),true)

static func _tanks(m: Foundry) -> void:
	for i in 2:
		var x := -0.205 if i == 0 else 0.23
		var capacity := 3 if i == 0 else 5
		var r := 0.141 if i == 0 else 0.18
		for mark in capacity+1:
			m.rim(Vector3(x,0.4+mark*0.165,0.075),r,0.025 if mark in [0,capacity] else 0.009,BRASS,true)
		for dx: float in [-1.0,1.0]:
			m.disc(x+dx*r,0.36,0.075,0.024,capacity*0.165+0.06,COPPER,6)
		m.disc(x,0.35,0.075,r,0.05,IRON)

static func _fluids(root: Node3D, m: Foundry) -> void:
	for i in 2:
		var r := 0.134 if i == 0 else 0.169
		m.disc(0,0,0,r,0.155,Color("#318898"))
		m.disc(0,0.155,0,r,0.01,STREAM)
		m.put(root,"Fluid%d"%i,Vector3(-0.205 if i==0 else 0.23,0.4,0.075),true)

static func _station(root: Node3D, m: Foundry, a: Dictionary) -> void:
	_plinth(m)
	if a.id.begins_with("mine_valve_"):
		m.disc(0,0.33,-0.1,0.13,0.8,COPPER)
		for y: float in [0.4,0.59,1.0,1.11]:
			m.disc(0,y,-0.1,0.16,0.045,BRASS)
		m.tube([Vector3(0,1,-0.1),Vector3(0,1,0.18)],[0.09],IRON)
		m.tube([Vector3(0,0.51,-0.1),Vector3(0,0.51,0.42)],[0.11],COPPER)
		m.rim(Vector3(0,0.51,0.426),0.11,0.024,BRASS)
		# Cast grate directly below the outlet. Separate brass gutters
		# keep each of the three adjacent stations visually distinct.
		m.disc(0,0.012,0.735,0.213,0.04,SLATE,8)
		m.rim(Vector3(0,0.052,0.735),0.214,0.023,BRASS,true,8)
		for i in range(-2,3):
			m.beam(Vector3(i*0.064,0.049,0.735),Vector3(0.034,0.026,0.37-absf(i)*0.048),IRON)
		m.put(root,"Pipe")
		m.spindle(Vector3.ZERO,0.355,BRASS,5)
		m.ell(Vector3(0.35,0,0.07),Vector3.ONE*0.078,WOOD)
		m.put(root,"Wheel",Vector3(0,1,0.2))
		m.tube([Vector3(0,0.5,0.41),Vector3(0,0.47,0.61),Vector3(0,0.31,0.71),Vector3(0,0.045,0.79)],[0.047,0.047,0.04,0.062],STREAM,6)
		m.rim(Vector3(0,0.072,0.735),0.128,0.011,TEAL,true,9)
		m.put(root,"Flow",Vector3.ZERO,true)
		for angle: float in [-0.785,0.785]:
			m.beam(Vector3(0,0,0.063),Vector3(0.045,0.252,0.038),COAL,Vector3(0,0,angle))
		m.put(root,"Blocked",Vector3(0,1,0.28),true)
		m.rim(Vector3(0,0,0.063),0.108,0.02,TEAL)
		m.put(root,"Clear",Vector3(0,1,0.28),true)
	else:
		_tanks(m)
		m.put(root,"Tanks")
		_fluids(root,m)
		var to_big: bool = a.id.ends_with("_big")
		var exchange: bool = a.id.contains("_to_")
		var fill: bool = a.id.contains("_fill_")
		var v := (Vector3.RIGHT if to_big else Vector3.LEFT) if exchange else (Vector3.DOWN if fill else Vector3.UP)
		var origin := Vector3(0 if exchange else (0.23 if to_big else -0.205),1.32 if exchange else 1.47,0.22)
		var edge := Vector3(-v.y,v.x,0)*0.098
		m.tube([origin-v*0.17,origin+v*0.1],[0.036],INLAY)
		m.tri(origin+v*0.2,origin+v*0.045+edge,origin+v*0.045-edge,INLAY)
		m.put(root,"Arrow",Vector3.ZERO,true)
	var tag := Label3D.new()
	tag.text = str(a.station_number)
	tag.font_size = 34
	tag.pixel_size = 0.009
	tag.outline_size = 11
	tag.position.y = 1.72 if a.id.begins_with("mine_valve_") else 1.99
	tag.modulate = INLAY
	tag.outline_modulate = SLATE
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.add_child(tag)

static func _landing(root: Node3D, m: Foundry, exit: bool) -> void:
	# Treads are flush with the walkable tile. Each strip catches a little
	# more light towards daylight or darkens into the descent.
	m.beam(Vector3(0,0.038,0),Vector3(1.13,0.048,1.2),SLATE)
	for i in 5:
		var z := (i-2)*0.218
		var fade := float(i)/5.0 if exit else 1.0-float(i)/5.0
		m.beam(Vector3(0,0.067,z),Vector3(0.92,0.02,0.187),EDGE.lerp(SLATE,fade))
		m.beam(Vector3(0,0.081,z+0.078),Vector3(0.89,0.009,0.016),BRASS)
	for x: float in [-0.52,0.52]:
		m.beam(Vector3(x,0.075,0),Vector3(0.105,0.11,1.22),ROCK)
		for z: float in [-0.5,0.5]:
			m.disc(x,0.09,z,0.105,0.19,IRON,6)
			m.disc(x,0.28,z,0.12,0.04,BRASS,6)
	m.put(root,"Treads")
	if exit:
		for j in 2:
			var z := -0.27+0.33*j
			m.tube([Vector3(-0.30,0.104,z+0.2),Vector3(0,0.104,z),Vector3(0.30,0.104,z+0.2)],[0.041],INLAY)
		m.put(root,"Daylight",Vector3.ZERO,true)
		return
	for x: float in [-0.52,0.52]:
		m.jewel(Vector3(x,0.385,-0.5),0.082,0.129,TEAL)
	for i in 8:
		var a := i*TAU/8.0
		m.jewel(Vector3(0.62*cos(a),0.12,0.62*sin(a)),0.025,0.067,INLAY)
	m.put(root,"Wisps",Vector3.ZERO,true)
	# The lock carries two separate latches. A diamond marks the shrine
	# latch, a sword the enemy latch. Story never asks for the latter.
	for side: int in [-1,1]:
		var start := Vector3(0.54*side,0.296,-0.5)
		var end := Vector3(-0.54*side,0.296,0.5)
		var dye := COAL if side==1 else INLAY
		m.tube([start,Vector3(0,0.243,0),end],[0.042],IRON)
		for i in 8:
			var link := start.lerp(end,(i+0.5)/8.0)
			m.beam(link,Vector3(0.082,0.058,0.131),BRASS if i%2 else COPPER,Vector3(0,-side*0.825,0))
		var at := start+Vector3(0,0.129,0.0)
		m.disc(at.x,at.y-0.078,at.z,0.222,0.089,SLATE,8)
		m.rim(at,0.211,0.016,BRASS,true,8)
		if side==1:
			m.beam(at,Vector3(0.046,0.045,0.306),dye)
			m.beam(at+Vector3.BACK*0.066,Vector3(0.171,0.044,0.036),dye)
			m.put(root,"BladeLatch",Vector3.ZERO,true)
		else:
			m.rim(at,0.156,0.021,dye,true,4)
			m.jewel(at,0.051,0.067,dye)
			m.put(root,"ShrineLatch",Vector3.ZERO,true)
	m.beam(Vector3(0,0.31,0),Vector3(0.42,0.29,0.14),BRASS)
	m.rim(Vector3(0,0.455,0),0.126,0.034,BRASS)
	m.jewel(Vector3(0,0.32,0.077),0.065,0.096,SLATE)
	m.put(root,"Seal")
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE*1.95
	var face := MeshInstance3D.new()
	face.name = "Portal"
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://pilgrimage3d/dungeon_portal.gdshader")
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.mesh = plane
	face.material_override = surface
	face.position.y = 0.165
	root.add_child(face)

static func _coffer(root: Node3D, m: Foundry) -> void:
	m.beam(Vector3(0,0.12,0),Vector3(0.99,0.15,0.68),IRON)
	for x: float in [-0.444,0.444]:
		m.beam(Vector3(x,0.335,0),Vector3(0.08,0.39,0.61),WOOD)
		for z: float in [-0.29,0.29]:
			m.beam(Vector3(x,0.28,z),Vector3(0.11,0.47,0.10),BRASS)
			m.ell(Vector3(x,0.43,z*1.17),Vector3.ONE*0.032,IRON,Vector3.ZERO,6)
	for z: float in [-0.29,0.29]:
		for n in 3:
			m.beam(Vector3(0,0.22+n*0.126,z),Vector3(0.84,0.12,0.066),WOOD.lightened(n*0.08))
	for y in [0.17,0.5]:
		m.beam(Vector3(0,y,0.315),Vector3(0.99,0.04,0.067),BRASS)
	m.put(root,"Coffer")
	# The curved lid hinges on the back edge of the strongbox.
	for i in 9:
		var a := PI*((i+0.5)/9.0)
		var p := Vector3(0,0.253*sin(a),0.31-0.31*cos(a))
		m.beam(p,Vector3(0.974,0.105,0.078),WOOD.lightened(0.045*(i%3)),Vector3(a,0,0))
		for x: float in [-0.426,0.426]:
			m.beam(p+Vector3.RIGHT*x,Vector3(0.10,0.126,0.106),BRASS,Vector3(a,0,0))
	m.beam(Vector3(0,-0.05,0.652),Vector3(0.195,0.24,0.073),BRASS)
	m.put(root,"Lid",Vector3(0,0.535,-0.31))
	m.jewel(Vector3(0,0.49,0.399),0.064,0.099,INLAY)
	m.put(root,"Lock",Vector3.ZERO,true)

static func _book(root: Node3D, m: Foundry) -> void:
	_plinth(m)
	m.beam(Vector3(0,0.58,0),Vector3(0.22,0.64,0.3),WOOD)
	m.beam(Vector3(0,0.94,0),Vector3(0.87,0.12,0.66),COPPER)
	for side: float in [-1.0,1.0]:
		var p := Vector3(0.19*side,1.048,0)
		m.beam(p,Vector3(0.37,0.074,0.54),INLAY,Vector3(0,0,0.124*side))
		for i in 6:
			m.beam(p+Vector3(0,0.042,i*0.060-0.166),Vector3(0.226,0.011,0.017),WOOD,Vector3(0,0,0.124*side))
	m.beam(Vector3(0.061,1.085,0.12),Vector3(0.04,0.01,0.42),Color("#a13331"))
	m.put(root,"Ledger")

static func _opened(s: State, a: Dictionary) -> bool:
	if s.mode == "shadow_field":
		return s.flags.get("beyond",{}).get("shadow_world",{}).get("claimed",{}).has(a.id)
	var tier: int = s.flags.get("rift_tier",1) if s.place == "rift" else 0
	return s.claimed.has("%s:%d:%d"%[s.place,s.floor_no,tier])

static func _sync_tanks(root: Node3D, s: State) -> void:
	var reading := _puzzle._read(s)
	(root as Drive).indicate(Vector2(floori(reading/10.0),reading%10),false,s.flags.get("reduced",false))

static func sync(node: Node3D, anchor: Dictionary, s: State, valves: Vector3, clock: float) -> void:
	var kind: String = anchor.kind
	if kind in OUTSIDE:
		Mouth.sync(node.get_child(0),anchor,s)
		return
	if anchor.id == "shadow_exit":
		Mouth.sync(node.get_child(0),{"kind":"shadow"},s)
		return
	var t := 0.0 if s.flags.get("reduced",false) else s.elapsed
	match kind:
		"shrine":
			var done := _puzzle.solved(s)
			(node.get_node("Sealed") as Node3D).visible = not done
			var lit := node.get_node("Awake") as Node3D
			lit.visible = done
			lit.rotation.y = t*1.7
			match int(node.get_meta("rule")):
				0:
					(node as Drive).indicate(Vector2(_puzzle._read(s),0),true,s.flags.get("reduced",false))
				1:
					for i in 3:
						var stream := node.get_node("Stream%d"%i) as Node3D
						var amount := valves[i] if _puzzle._mine_variant(s) else (0.0 if _puzzle._read(s) & (1<<i) else 1.0)
						stream.visible = amount > 0.01
						stream.scale.y = maxf(0.01,amount)
						stream.position.y = 1.10-stream.scale.y*0.74
				3: _sync_tanks(node,s)
				_:
					var gem := node.get_node("Gem") as Node3D
					gem.rotation.y = t
					gem.position.y = 0.96+0.053*sin(t*2.4)
		"mine_station":
			if anchor.id.begins_with("mine_valve_"):
				var index := int(anchor.station_number)-1
				var amount := valves[index]
				(node.get_node("Wheel") as Node3D).rotation.z = amount*1.67
				(node.get_node("Blocked") as Node3D).visible = amount < 0.5
				(node.get_node("Clear") as Node3D).visible = amount >= 0.5
				var flow := node.get_node("Flow") as Node3D
				flow.visible = amount>0.02
				var pulse := 1.0 if s.flags.get("reduced",false) else 0.93+0.12*sin(clock*15+index)
				flow.scale.x = maxf(0.01,amount*pulse)
			else:
				_sync_tanks(node,s)
		"stairs":
			var solved := _puzzle.solved(s)
			var cleared := s.difficulty==0 or _combat.cleared(s)
			var opened := solved and cleared
			(node.get_node("BladeLatch") as Node3D).visible = not cleared
			(node.get_node("ShrineLatch") as Node3D).visible = not solved
			(node.get_node("Seal") as Node3D).visible = not opened
			var portal := node.get_node("Portal") as MeshInstance3D
			portal.visible = opened
			var wisps := node.get_node("Wisps") as Node3D
			wisps.visible = opened
			if opened:
				(portal.material_override as ShaderMaterial).set_shader_parameter("phase",t)
				wisps.position.y = 0.145+0.056*sin(t*2.8)
				wisps.rotation.y = -t*0.51
		"treasure":
			var opened := _opened(s,anchor)
			(node.get_node("Lid") as Node3D).rotation.x = -1.89 if opened else 0.0
			(node.get_node("Lock") as Node3D).visible = not opened
		"spirit":
			(node.get_node("Spirit") as Node3D).position.y = 0.024+0.072*sin(t*2.0)
