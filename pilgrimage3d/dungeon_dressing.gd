extends RefCounted
## Worn rails trace the real routes. High details sit along back walls.
const Foundry = preload("res://pilgrimage3d/dungeon_fittings.gd")
const Rooms = preload("res://world/rooms.gd")
const State = preload("res://core/state.gd")
const OAK := Color("#75422c")
const TAR := Color("#37282a")
const CUT := Color("#c1854d")
const IRON := Color("#394253")
const BRONZE := Color("#ae7340")
const STEEL := Color("#a89c8d")
const BRASS := Color("#e2a650")
const FIRE := Color("#ffdc81")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK

static func build(world: RefCounted, s: State) -> Node3D:
	var scene := Node3D.new()
	if s.place != "dungeon0" or s.mode != "dungeon" or s.floor_no not in [1,2,3,4,5]:
		return scene
	var rooms: Rooms = world.interior
	var m := Foundry.new()
	var fire := Foundry.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = s.seed_value ^ (s.floor_no*6841)
	var seen := {}
	var junctions := {}
	var main := true
	for route: Array in Rooms.FLOOR_STYLES[s.floor_no-1]:
		for idx in range(1, route.size()):
			var start := rooms._center(route[idx-1])
			var end := rooms._center(route[idx])
			var dir := (end-start).sign()
			var dist := absi(end.x-start.x)+absi(end.y-start.y)
			_route_mark(m,fire,Vector3(start.x,0,start.y),Vector3(dir.x,0,dir.y),main)
			for n in range(1,dist):
				var p := start+dir*n
				if not seen.has(p):
					_rails(m,p,dir,rng)
					seen[p] = true
			for point: Vector2i in [start,end]:
				if not junctions.has(point):
					var c := Vector3(point.x,0,point.y)
					_turntable(m,c)
					_trim(m,fire,rooms,point,rng)
					junctions[point] = true
			var mouth := start+dir
			while mouth != end and rooms.cells[mouth].ground!="road":
				mouth += dir
			# The eastern and western chambers can share a wall, so also
			# frame their threshold where the entrance lacks a road tile.
			var center := mouth if mouth != end else start+dir*floori(dist*0.5)
			_braces(m,fire,Vector3(center.x,0,center.y),dir)
		main = false
	m.put(scene,"PitWorks")
	fire.put(scene,"Gaslamps",Vector3.ZERO,true)
	return scene

static func _rails(m: Foundry,p: Vector2i,d: Vector2i,rng: RandomNumberGenerator) -> void:
	var c := Vector3(p.x,0,p.y)
	var across := X if d.y else Z
	var along := Z if d.y else X
	var yaw := PI*0.5 if d.y else 0.0
	for sg: int in [-1,1]:
		var sleeper := c+along*(0.247*sg + rng.randf_range(-0.02,0.02))
		var angle := Vector3(0,yaw+rng.randf_range(-0.055,0.055),0)
		m.beam(sleeper+UP*0.024,Vector3(0.157,0.051,rng.randf_range(0.94,1.09)),OAK.lerp(TAR,rng.randf_range(0,0.56)),angle)
		for side: int in [-1,1]:
			m.beam(sleeper+across*side*0.417+UP*0.055,Vector3(0.053,0.018,0.054),BRONZE)
		var rail := c+across*sg*0.296
		m.beam(rail+UP*0.059,Vector3(1.0,0.043,0.084),IRON,Vector3(0,yaw,0))
		m.beam(rail+UP*0.081,Vector3(0.992,0.018,0.048),STEEL,Vector3(0,yaw,0))

static func _turntable(m:Foundry, c: Vector3) -> void:
	m.disc(c.x,0.01,c.z,0.58,0.042,IRON,14)
	m.rim(c+UP*0.051,0.52,0.026,BRONZE,true,14)
	for i in range(-2,3):
		m.beam(c+Z*0.172*i+UP*0.052,Vector3(0.89-absf(i)*0.123,0.023,0.158),OAK.lightened(0.05*absf(i)))
	m.disc(c.x,0.061,c.z,0.129,0.018,BRONZE,8)

static func _braces(m: Foundry, fire: Foundry, c: Vector3, d: Vector2i) -> void:
	var across := X if d.y else Z
	var turn := PI*0.5 if d.y else 0.0
	for side: int in [-1,1]:
		var p: Vector3 = c + across*1.36*side
		var ht := 2.46 if side == -1 else 1.76
		m.beam(p+UP*ht*0.5,Vector3(0.22,ht,0.24),OAK)
		m.beam(p+UP*ht*0.48+across*0.112,Vector3(0.085,ht*0.85,0.06),CUT.darkened(0.25),Vector3(0,turn,0))
		for y: float in [0.16,0.32,ht-0.23]:
			m.beam(p+UP*y,Vector3(0.256,0.085,0.27),IRON)
			m.beam(p+UP*y+Vector3(0.05,0,0.144),Vector3.ONE*0.056,BRONZE)
		m.beam(p+UP*ht-across*0.25*side,Vector3(0.29,0.207,0.87),OAK,Vector3(0,turn,0))
		m.beam(p+UP*(ht-0.31)-across*side*0.301,Vector3(0.147,0.81,0.162),CUT.darkened(.24),Vector3(side*-0.79,turn,0))
		if side == -1:
			var light: Vector3 = p+across*0.56+UP*(ht-0.52)
			m.tube([light+UP*.49,light],[.018],IRON)
			m.disc(light.x,light.y+0.09,light.z,.157,.071,BRONZE,6)
			m.disc(light.x,light.y-.181,light.z,.139,.055,IRON,6)
			fire.disc(light.x,light.y-.13,light.z,.105,.23,FIRE,6)

static func _trim(m: Foundry, fire: Foundry, rooms: Rooms, center: Vector2i,rng:RandomNumberGenerator) -> void:
	var c := Vector3(center.x,0,center.y)
	# Reserve door openings and walkable floor for actors and puzzle stations.
	for dx in range(-2,3):
		if rooms.cells.has(center+Vector2i(dx,-4)): continue
		var p := c+X*dx-Z*3.296
		if posmod(dx,2)==0:
			m.beam(p+UP,Vector3(0.178,2.14,.213),OAK)
			m.beam(p+UP*1.43,Vector3(.211,.083,.229),IRON)
			m.beam(p+UP*.15,Vector3(.241,.216,.236),BRONZE)
		else:
			for j in 4:
				var crystal := p+X*(-.29+j*.185)+Z*.077
				var h := rng.randf_range(.27,.82)
				m.tube([crystal,crystal+UP*h*.64,crystal+UP*h+X*(j-1.5)*.089],[.096,.113,.005],Color("#49888a"),5)
				fire.jewel(crystal+UP*h*.53+Z*.111,.024,h*.183,Color("#6ce3ce"))
		m.beam(p+UP*1.87,Vector3(1.0,.21,.29),OAK)
		m.beam(p+UP*1.959+Z*.13,Vector3(.98,.028,.077),CUT)
	# A winch and coiled rope embedded in a chamber wall.
	var wall := center
	while rooms.cells.has(wall+Vector2i.LEFT): wall += Vector2i.LEFT
	if center.x-wall.x in [3,4]:
		var axle := Vector3(wall.x-0.24,0.87,wall.y)
		for z: float in [-.55,.55]:
			m.beam(axle+Vector3(0,0,z),Vector3(.14,1.72,.17),OAK)
			m.beam(axle+Vector3(0,-.58,z),Vector3(.214,.094,.21),IRON)
		m.tube([axle-Z*.71,axle+Z*.71],[.145],TAR)
		for k in 10:
			m.rim(axle+Z*(k-4.5)*.074,.174,.039,BRASS.darkened((k%2)*.18))
		m.spindle(axle+Z*.698,.363,BRONZE)
		# A pulley and return cable carry the winch up the stonework.
		var pulley := axle+UP*0.99
		m.beam(pulley-X*0.075,Vector3(0.27,0.31,0.20),IRON)
		m.spindle(pulley+Z*0.14,0.193,BRONZE,4)
		m.tube([axle+X*0.197,pulley+X*0.185,pulley+UP*0.177,pulley-X*0.186,axle-X*0.197],[0.025],CUT,5)
		for j in 4:
			var load := axle-Z*(0.91+j*0.255)
			if rooms.cells.has(wall+Vector2i(0,-j-1)+Vector2i.LEFT):
				continue
			m.beam(load-UP*0.71,Vector3(0.29,0.255,0.204),OAK.darkened(j*0.081))
			m.beam(load-UP*0.61,Vector3(0.314,0.049,0.216),IRON)
			m.jewel(load-UP*0.54,0.104,0.17,STEEL)

# Small inlaid points on the first two sleepers of each leg. The main
# freight line leads to the stairs. The lateral haul bears a cache diamond.
static func _route_mark(m: Foundry, fire: Foundry, p: Vector3, d: Vector3, freight: bool) -> void:
	var side := UP.cross(d)
	var center := p+1.36*d+UP*0.095
	m.disc(center.x,0.063,center.z,0.268,0.024,TAR,8)
	m.rim(center,0.242,0.015,BRASS,true,8)
	if freight:
		for row: int in [-1,1]:
			var tip := center+UP*0.018+d*(row*0.068+0.035)
			fire.tube([tip+side*0.117-d*0.091,tip,tip-side*0.117-d*0.091],[0.026],FIRE,5)
	else:
		fire.rim(center+UP*0.015,0.163,0.025,Color("#8fe1ef"),true,4)
		fire.jewel(center+UP*0.021,0.05,0.056,FIRE)
