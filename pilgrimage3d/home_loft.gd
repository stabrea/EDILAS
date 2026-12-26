extends RefCounted
## Four low oak risers wrap the corner. Both ends turn back to meet the
## walls, leaving the washroom mat and the kitchen cupboard at floor level.
const House = preload("res://pilgrimage3d/buildings.gd")
const Batch = preload("res://pilgrimage3d/prop_batch.gd")
const RISE := .16
const LEVELS := 4
const TOP := LEVELS*RISE
const SOUTH := -1.70
const EAST := -2.50
const SOUTH_RUN := .26
const EAST_RUN := .31
const WEST_RUN := .336
const NORTH_RUN := .30
const WEST_CUT := 4.02
const NORTH_CUT := 1.62
const OAK := [Color("ab7049"),Color("985d3b"),Color("a56744"),Color("b4754d"),Color("a56a49")]
const WALNUT := Color("613725")
const HONEY := Color("d79a5c")
const GOLD := Color("dda654")
const BONE := Color("ffe0ad")
const WINE := Color("8b3040")
const TEAL := Color("246065")
static var _boards: ArrayMesh
static var _details: ArrayMesh

static func height(p: Vector2) -> float:
	# Clip against the same two recesses as the landing boards.
	if p.x< -7.5 or p.y< -5.5 or (p.x< -6.5 and p.y< -3.5) or (p.x< -5.5 and p.y< -4.5): return 0.0
	# The four distances are in treads. The furthest face controls the
	# height even when the player crosses a mitre diagonally.
	var front := maxf((p.y-SOUTH)/SOUTH_RUN,(p.x-EAST)/EAST_RUN)
	var turn := maxf((p.y-p.x-WEST_CUT)/WEST_RUN,(p.x-p.y-NORTH_CUT)/NORTH_RUN)
	var tread := maxf(front,turn)
	if tread<=-.30: return TOP
	if tread>=LEVELS-.70: return 0.0
	# Round off only the nosing. Footfalls in the middle of each board
	# remain level, and reversing direction retraces exactly the same path.
	var edge := roundf(tread)
	return RISE*(LEVELS-edge-smoothstep(-.30,.30,tread-edge))

static func build() -> Node3D:
	if not _boards:
		var wood := House.Surface.new()
		var detail := Batch.new()
		_landing(wood)
		for i: int in LEVELS:
			_step(wood,i)
		_runner(detail)
		_dresser(detail)
		_slippers(detail)
		if not House._finish: House._materials()
		_boards = ArrayMesh.new()
		wood.bake(_boards,House._finish)
		_details = detail.timber.finish()
	var room := MeshInstance3D.new()
	room.name = "SleepingLoft"
	room.mesh = _boards
	var linen := MeshInstance3D.new()
	linen.name = "Bedside"
	linen.mesh = _details
	room.add_child(linen)
	return room

# The two one-metre setbacks in the northwest wall match world/rooms.gd.
static func _landing(m: House.Surface) -> void:
	# These faces show when the orbit camera cuts away the far wall.
	var front := _edge(0)
	var skirting := [front[4],Vector3(-5.47,TOP,-5.47),Vector3(-5.47,TOP,-4.5),
		Vector3(-6.47,TOP,-4.5),Vector3(-6.47,TOP,-3.5),Vector3(-7.47,TOP,-3.5),front[0]]
	for j: int in skirting.size()-1:
		_skirt(m,skirting[j],skirting[j+1])
	var row := 0
	for segment: Array in [[-5.47,-4.5,-5.47],[-4.5,EAST-NORTH_CUT,-6.47],
			[EAST-NORTH_CUT,-3.5,-6.47],[-3.5,WEST_CUT-7.47,-7.47],[WEST_CUT-7.47,SOUTH,-7.47]]:
		var start: float = segment[0]
		var end: float = segment[1]
		var count := ceili((end-start)/.202)
		for i: int in count:
			var z0 := lerpf(start,end,float(i)/count)
			var z1 := lerpf(start,end,float(i+1)/count)
			var a := Vector3(maxf(segment[2],z0-WEST_CUT),TOP,z0)
			var b := Vector3(minf(EAST,z0+NORTH_CUT),TOP,z0)
			var c := Vector3(maxf(segment[2],z1-WEST_CUT),TOP,z1)
			var d := Vector3(minf(EAST,z1+NORTH_CUT),TOP,z1)
			var join := .82+.14*(row%3)
			var rear := a+Vector3.RIGHT*join
			var seam := c+Vector3.RIGHT*join
			m.face(a,c,seam,rear,OAK[row%5],Color.TRANSPARENT,House.Finish.WOOD)
			m.face(rear,seam,d,b,OAK[(row+2)%5],Color.TRANSPARENT,House.Finish.WOOD)
			row+=1

static func _skirt(m: House.Surface,a: Vector3,b: Vector3) -> void:
	m.face(Vector3(a.x,0,a.z),Vector3(b.x,0,b.z),b,a,WALNUT,OAK[1],House.Finish.WOOD)

static func _edge(i: int) -> PackedVector3Array:
	var y := TOP-i*RISE
	var z := SOUTH+i*SOUTH_RUN
	var x := EAST+i*EAST_RUN
	var west := WEST_CUT+i*WEST_RUN
	var north := NORTH_CUT+i*NORTH_RUN
	return PackedVector3Array([Vector3(-7.47,y,-7.47+west),Vector3(z-west,y,z),
		Vector3(x,y,z),Vector3(x,y,x-north),Vector3(-5.47+north,y,-5.47)])

static func _step(m: House.Surface,i: int) -> void:
	var rim := _edge(i)
	var previous := _edge(i-1) if i>0 else PackedVector3Array()
	if i>0:
		_skirt(m,previous[0]+Vector3.DOWN*RISE,rim[0])
		_skirt(m,rim[4],previous[4]+Vector3.DOWN*RISE)
	for j: int in 4:
		var a := rim[j]
		var b := rim[j+1]
		var down := Vector3.DOWN
		if i>0:
			m.face(previous[j]+down*RISE,a,b,previous[j+1]+down*RISE,OAK[(i+j)%5],Color.TRANSPARENT,House.Finish.WOOD)
		m.face(a+down*RISE,b+down*RISE,b,a,OAK[(i+j+3)%5],WALNUT,House.Finish.WOOD)
		# A proud, bevelled lip and a dark rebate beneath it make the
		# drop visible from the landing as well as from the kitchen.
		var out := (b-a).cross(Vector3.UP).normalized()
		var top := out*.017+down*.009
		var bottom := out*.017+down*.043
		m.face(a,a+top,b+top,b,HONEY,Color.TRANSPARENT,House.Finish.WOOD)
		m.face(a+bottom,b+bottom,b+top,a+top,OAK[0],HONEY,House.Finish.WOOD)
		m.face(a+bottom,a+down*.055,b+down*.055,b+bottom,WALNUT)

static func _runner(m: Batch) -> void:
	# A narrow wool runner continues down the face of each riser.
	m.timber.finish_type = m.timber.WOOL
	var width := .86
	for i: int in LEVELS:
		var lip := Vector3(-4,TOP-i*RISE,SOUTH+i*SOUTH_RUN+.022)
		var run := .33 if i==LEVELS-1 else SOUTH_RUN
		for strip: Array in [[0.,width,WINE],[-.376,.024,GOLD],[.376,.024,GOLD],[-.32,.011,BONE],[.32,.011,BONE]]:
			var inset := 0.0 if strip[0]==0.0 else .003
			var base := lip+Vector3(strip[0],-RISE,inset)
			m.box(base+Vector3.UP*.082,Vector3(strip[1],.164,.014),strip[2])
			m.box(base+Vector3(0,.007+inset,run*.5),Vector3(strip[1],.012,run),strip[2])
		for x: float in [-.185,0.,.185]:
			var point := lip+Vector3(x,-RISE+.015,run*.55)
			m.box(point,Vector3(.091,.004,.091),GOLD,Vector3(0,PI*.25,0))
			m.box(point+Vector3.UP*.003,Vector3(.049,.003,.049),TEAL,Vector3(0,PI*.25,0))
	for i: int in 25:
		m.box(Vector3(-4+(i-12)*.034,.005,SOUTH+(LEVELS-1)*SOUTH_RUN+.39),Vector3(.017,.007,.081),BONE)

static func _dresser(m: Batch) -> void:
	# The switchable lamp rises through the centre collar. Everything
	# taller than a slipper stays inside the lamp's existing solid cell.
	var p := Vector3(-3,TOP,-4)
	m.timber.finish_type = m.timber.HIDE
	for x: float in [-.337,.337]:
		for z: float in [-.194,.194]:
			var foot := p+Vector3(x,0,z)
			m.tube(foot,foot+Vector3.UP*.13,.044,.060,WALNUT,8)
	m.box(p+Vector3.UP*.40,Vector3(.79,.61,.51),WALNUT)
	m.box(p+Vector3.UP*.104,Vector3(.828,.063,.55),OAK[1])
	m.box(p+Vector3.UP*.718,Vector3(.856,.062,.57),OAK[3])
	for i: int in 3:
		var drawer := p+Vector3(0,.229+i*.178,.266)
		m.box(drawer,Vector3(.736,.162,.041),OAK[i])
		m.box(drawer+Vector3.BACK*.024,Vector3(.65,.115,.019),WALNUT)
		m.box(drawer+Vector3.BACK*.036,Vector3(.623,.091,.014),OAK[4-i])
		m.timber.finish_type = m.timber.BRASS
		for side: float in [-1.,1.]:
			var stud := drawer+Vector3(side*.226,.009,.049)
			m.pot(stud,Vector3(.035,.035,.014),GOLD,8)
			m.timber.tube([stud,stud+Vector3(-.025,-.026,.034),stud+Vector3(0,-.054,.036),
				stud+Vector3(.025,-.026,.034),stud],[.007,.007,.007,.007,.007],GOLD,6)
		m.timber.finish_type = m.timber.HIDE
	m.tube(p+Vector3.UP*.749,p+Vector3.UP*.777,.107,.086,GOLD,12)
	m.timber.finish_type = m.timber.WOOL
	for i: int in 3:
		var cloth := p+Vector3(-.254+.008*i,.778+.056*i,.029)
		var dye: Color = [TEAL,BONE,WINE][i]
		m.box(cloth,Vector3(.256,.056,.312),dye)
		m.tube(cloth+Vector3(-.129,0,.154),cloth+Vector3(.129,0,.154),.029,.029,dye,8)
		m.box(cloth+Vector3(.07,.029,0),Vector3(.018,.004,.317),HONEY)
	m.timber.finish_type = m.timber.GLASS
	var flask := p+Vector3(.244,.749,.027)
	m.timber.loft([[flask.y,.05,.05,flask.x,flask.z],[flask.y+.09,.078,.078,flask.x,flask.z],
		[flask.y+.137,.032,.032,flask.x,flask.z],[flask.y+.192,.036,.036,flask.x,flask.z]],TEAL,12)
	m.tube(flask+Vector3.UP*.19,flask+Vector3.UP*.214,.036,.032,HONEY,10)

static func _slippers(m: Batch) -> void:
	m.timber.finish_type = m.timber.HIDE
	for side: float in [-1.,1.]:
		var toe := Vector3(-4.24+side*.088,TOP+.046,-2.50+side*.028)
		var turn := Vector3(0,side*.11,0)
		m.timber.ell(toe,Vector3(.07,.02,.143),WALNUT,turn,10)
		m.timber.ell(toe+Vector3(0,.018,-.036),Vector3(.058,.021,.091),HONEY,turn,10)
		m.timber.ell(toe+Vector3(.005*side,.037,.056),Vector3(.068,.05,.094),WINE,turn,10)
		m.box(toe+Vector3(0,.083,.034),Vector3(.069,.011,.018),GOLD,turn)
