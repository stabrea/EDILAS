extends RefCounted
## The ridge, principal rafters and dormer cheeks are all set out from the
## same wall plate. The underside is visible from the rooms below.
const Buildings = preload("res://pilgrimage3d/buildings.gd")
const F = Buildings.Finish
const OAK = Buildings.OAK
const BARK = Buildings.BARK
const IRON = Buildings.IRON
const BRASS = Buildings.BRASS
const HALF := 7.84
const RUN := 6.0
const TILE := .49
const ROWS := 16
const FRONT := 4.5
const JAMB := .98
const HEAD := 1.36
const CROWN := 2.16

static func build(b: Buildings.Builder, kind: String) -> void:
	var windows: Array[float] = [0.0]
	if kind == "tavern":
		windows = [-3.92,3.92]
	elif kind == "shop":
		windows = [-3.92]
	var peak := b.eave+b.rise
	var pitch := b.rise/5.5
	b.frame = Basis.IDENTITY
	_trusses(b,windows,peak,pitch)
	for side: float in [-1,1]:
		_pitch(b,side,windows,peak,pitch)
		_gable(b,side)
	for x: float in windows:
		_dormer(b,x,peak-FRONT*pitch,pitch)
	_rolls(b,peak)
	_stack(b,5.12 if kind == "tavern" else -5.12,peak,pitch,kind == "tavern")

static func _trusses(b: Buildings.Builder, windows: Array[float], peak: float, pitch: float) -> void:
	b.box(Vector3(0,peak-.095,0),Vector3(2*HALF,.24,.21),BARK)
	for i: int in range(-8,9):
		var x := float(i)*JAMB
		var principal := absi(i) in [2,6]
		var top := Vector3(x,peak-.095,0)
		if principal:
			var foot := Vector3(x,b.eave-.09,0)
			b.beam(foot-Vector3.BACK*5.46,foot+Vector3.BACK*5.46,.24,BARK)
			b.beam(foot,top,.22,OAK)
			b.box(foot,Vector3(.295,.33,.30),IRON)
			b.facet(foot+Vector3.DOWN*.21,Vector3(.12,.14,.12),BRASS)
		for side: float in [-1,1]:
			var down := Vector3(0,-pitch,side)
			var tail := top+down*RUN
			if principal:
				b.beam(Vector3(x,b.eave,0),top+down*2.73,.17,OAK)
			if side > 0 and windows.has(x):
				b.beam(top,top+down*(FRONT-HEAD/pitch),.135,OAK)
				b.beam(top+down*FRONT,tail,.135,OAK)
			else:
				b.beam(top,tail,.22 if principal else .135,BARK if principal else OAK)

# The open strip on the front pitch runs exactly between two tile joints.
# Split the boarding at the same joints so no ceiling crosses a window.
static func _pitch(b: Buildings.Builder, side: float, windows: Array[float], peak: float, pitch: float) -> void:
	var right := Vector3.RIGHT*side
	var edge := Vector3(0,peak-RUN*pitch,RUN*side)
	var up := Vector3(0,pitch,-side)
	var n := right.cross(up).normalized()
	var step := up*(RUN/ROWS)
	var rear := FRONT-HEAD/pitch
	var gap_lo := RUN-FRONT
	var gap_hi := RUN-rear
	var start := -HALF
	if side > 0:
		for x: float in windows:
			_deck(b,edge+right*start,right*(x-JAMB-start),up*RUN)
			_deck(b,edge+right*(x-JAMB),right*2*JAMB,up*gap_lo)
			_deck(b,edge+right*(x-JAMB)+up*gap_hi,right*2*JAMB,up*rear)
			start = x+JAMB
	_deck(b,edge+right*start,right*(HALF-start),up*RUN)

	for row: int in ROWS:
		var low := float(row)*RUN/ROWS
		var high := float(row+1)*RUN/ROWS
		var cut := side > 0 and low < gap_hi and high > gap_lo
		for i: int in range(-(row%2),32):
			var left := maxf(-HALF,(float(i)+.5*(row%2))*TILE-HALF)
			var end := minf(HALF,(float(i+1)+.5*(row%2))*TILE-HALF)
			var root := edge+step*row
			var slope := step
			if cut:
				for x: float in windows:
					if end <= x-JAMB or left >= x+JAMB:
						continue
					if left < x-JAMB-.001:
						end = x-JAMB
					elif end > x+JAMB+.001:
						left = x+JAMB
					elif high > gap_hi:
						root = edge+up*gap_hi
						slope = up*(high-gap_hi)
					else:
						end = left
			if end-left < .02:
				continue
			var tile := b.roof.lightened(b.rng.randf_range(0,.117)).darkened(b.rng.randf_range(0,.16))
			var lift := n*b.rng.randf_range(.052,.071)
			var a := root+right*(left+.006)+lift
			var c := root+right*(end-.006)+lift
			var tilt := slope-lift*.64
			var shoulder := (c-a)*.79+n*.021
			if side < 0:
				b.body.face(a,c,c+tilt,a+tilt,tile,tile.darkened(.36),F.CLAY)
			else:
				b.body.face(a,a+shoulder,a+shoulder+tilt,a+tilt,tile,tile.darkened(.32),F.CLAY)
				b.body.face(a+shoulder,c,c+tilt,a+shoulder+tilt,tile.darkened(.15),tile.darkened(.40),F.CLAY)
				b.body.triangle(a,c,a+shoulder,tile.lightened(.08),F.CLAY)
			b.body.face(a-lift,c-lift,c,a,tile.darkened(.47),tile.lightened(.08),F.CLAY)
	var half := right*HALF
	b.beam(edge-half-Vector3.UP*.045,edge+half-Vector3.UP*.045,.205,BARK)
	b.beam(edge-half+n*.048,edge+half+n*.048,.093,OAK)
	for sign_x: float in [-1,1]:
		var rake := edge+half*sign_x
		b.beam(rake,rake+up*RUN,.17,BARK)
		b.beam(rake+n*.092,rake+up*RUN+n*.092,.077,OAK)

static func _deck(b: Buildings.Builder, p: Vector3, across: Vector3, up: Vector3) -> void:
	b.body.face(p,p+across,p+across+up,p+up,Buildings.DARK)
	b.body.face(p+across,p,p+up,p+across+up,Color("845139"),Color("55322b"),F.WOOD)

static func _gable(b: Buildings.Builder, side: float) -> void:
	b.frame = Basis(Vector3.UP,side*PI*.5)
	var peak := b.eave+b.rise
	for face: float in [-1,1]:
		var z := 7.40+.10*face
		var apex := Vector3(0,peak,z)
		var left := Vector3(-5.5*face,b.eave-.02,z)
		b.body.triangle(b.frame*left,b.frame*Vector3(-left.x,left.y,z),b.frame*apex,b.plaster,F.LIME)
		var rail := z+.04*face
		b.box(Vector3(0,b.eave,rail),Vector3(11,.20,.18),BARK)
		b.box(Vector3(0,b.eave+b.rise*.70,rail),Vector3(.17,b.rise*.57,.15),BARK)
		for s: float in [-1,1]:
			b.beam(Vector3(5.46*s,b.eave,rail),Vector3(0,peak,rail),.156,BARK)
			b.beam(Vector3(3.1*s,b.eave,rail),Vector3(1.0*s,b.eave+.66*b.rise,rail),.151,OAK)
			for dx: float in [1.0,3.1,4.35]:
				var h := b.rise*(1.0-dx/5.5)
				b.box(Vector3(dx*s,b.eave+.5*h,rail),Vector3(.17,h,.16),BARK)
		# The back of the same leaded light faces the hall.
		b.frame = Basis(Vector3.UP,side*face*PI*.5)
		b.pane(0,b.eave+.30*b.rise,z*face+.034,1.39,.42*b.rise)
		b.frame = Basis(Vector3.UP,side*PI*.5)
	b.frame = Basis.IDENTITY

static func _dormer(b: Buildings.Builder, x: float, base: float, pitch: float) -> void:
	var center := Vector3(x,base,FRONT)
	var crown := center+Vector3.UP*CROWN
	var rear := center+Vector3(0,HEAD,-HEAD/pitch)
	var join := center+Vector3(0,CROWN,-CROWN/pitch)
	var span := Vector3.RIGHT*JAMB
	for face: float in [-1,1]:
		var offset := Vector3.BACK*.041*face
		var a := center-span*face+offset
		var c := center+span*face+offset
		var high := Vector3.UP*HEAD
		b.body.face(a,c,c+high,a+high,b.plaster,b.plaster.darkened(.08),F.LIME)
		b.body.triangle(a+high,c+high,crown+offset,b.plaster,F.LIME)
		b.body.triangle(rear+span*face,rear-span*face,rear+Vector3.UP*(CROWN-HEAD),BARK,F.WOOD)
		b.frame = Basis(Vector3.UP,PI if face < 0 else 0.0)
		b.pane(x*face,base+.72,FRONT*face+.074,1.39,1.04)
		b.frame = Basis.IDENTITY
	b.beam(center-span,center+span,.18,BARK)
	b.beam(rear-span,rear+span,.15,BARK)
	b.beam(center+Vector3.UP*HEAD,crown,.13,OAK)
	b.beam(center-span+Vector3.UP*HEAD,center+span+Vector3.UP*HEAD,.13,BARK)
	b.beam(crown,join,.146,BARK)
	for side: float in [-1,1]:
		var foot := center+span*side
		var knee := foot+Vector3.UP*HEAD
		var heel := rear+span*side
		b.body.triangle(foot,heel,knee,b.plaster,F.LIME)
		b.body.triangle(foot,knee,heel,b.plaster,F.LIME)
		b.beam(foot,knee,.15,BARK)
		b.beam(knee,heel,.15,BARK)
		b.beam(foot,heel,.153,IRON)
		b.beam(knee,crown,.145,OAK)
		var start := crown+Vector3.BACK*.23
		var across := Vector3.BACK*side
		var slope := (knee-crown)*1.19
		# Both cheek slopes stop on the valley. A rectangular sheet here
		# would pierce the main roof and hang down into the hall.
		var valley := slope+Vector3.BACK*(-slope.y/pitch)
		var n := across.cross(slope).normalized()
		var p := join if side > 0 else start
		var q := start if side > 0 else join
		var u := valley if side > 0 else slope
		var v := slope if side > 0 else valley
		b.body.face(p,q,q+v,p+u,Buildings.DARK)
		b.body.face(q,p,p+u,q+v,BARK,OAK,F.WOOD)
		b.beam(start,start+slope,.147,BARK)
		b.beam(start+n*.075,start+slope+n*.075,.067,Buildings.BIRCH)
		b.beam(start+slope,join+valley,.119,OAK)
		b.beam(join+valley,join,.115,IRON)
		for i: int in 4:
			var left := p+u*(i*.25)
			var right := q+v*(i*.25)
			var lower_left := left+u*.25
			var lower_right := right+v*.25
			for j: int in 9:
				var lo := j/9.0+.0015
				var hi := (j+1)/9.0-.0015
				var a := left.lerp(right,lo)
				var c := left.lerp(right,hi)
				var d := lower_left.lerp(lower_right,hi)
				var e := lower_left.lerp(lower_right,lo)
				var lift := n*.039
				var tint := b.roof.lightened(b.rng.randf_range(.02,.14))
				b.body.face(a,c,d+lift,e+lift,tint.darkened(.35),tint,F.CLAY)
				b.body.face(e+lift,d+lift,d,e,tint.darkened(.29))
	b.facet(crown+Vector3(0,.07,.23),Vector3(.112,.22,.105),BRASS)

static func _rolls(b: Buildings.Builder, peak: float) -> void:
	var cap := [Vector3(0,-.048,.17),Vector3(0,.103,.13),Vector3(0,.173,0),
		Vector3(0,.103,-.13),Vector3(0,-.048,-.17)]
	var step := (HALF+.105)*2/28.0
	for i: int in 28:
		var a := Vector3(-HALF-.105+i*step,peak,0)
		var c := a+Vector3.RIGHT*(step-.009)
		var tint := b.roof.lightened(b.rng.randf_range(.065,.16))
		for j: int in 4:
			var p: Vector3 = cap[j]
			var q: Vector3 = cap[j+1]
			b.body.face(a+p,c+p,c+q,a+q,tint,tint.lightened(.093),F.CLAY)
			b.body.triangle(c,c+q,c+p,tint.darkened(.21),F.CLAY)
			b.body.triangle(a,a+p,a+q,tint.darkened(.21),F.CLAY)
	for side: float in [-1,1]:
		b.facet(Vector3(side*HALF,peak+.161,0),Vector3(.14,.302,.145),BRASS)

static func _stack(b: Buildings.Builder, x: float, peak: float, pitch: float, twin: bool) -> void:
	var center := Vector3(x,peak,-1.68)
	var bottom := -1.14*pitch
	var width := 1.08 if twin else .80
	# A stepped apron follows the roof plane below the level brick courses.
	var hip := center+Vector3.UP*bottom
	var sill := center-Vector3.UP*(1.68*pitch-.008)
	var spread := Vector3.RIGHT*(width*.5+.075)
	var slope := Vector3(0,pitch,1)
	b.prism(sill+Vector3.UP*.062,spread+Vector3.RIGHT*.072,Vector3.UP*.062,slope*.53,IRON,F.METAL)
	for side: float in [-1,1]:
		var xoff := spread*side
		var zoff := Vector3.BACK*.43*side
		var a := sill+xoff+slope*.43*side
		var c := sill+xoff-slope*.43*side
		b.body.face(a,c,hip+xoff-zoff,hip+xoff+zoff,Buildings.STONE,IRON,F.STONEWORK)
		b.body.face(a-2*xoff,a,hip+xoff+zoff,hip-xoff+zoff,Buildings.STONE,IRON,F.STONEWORK)
	b.body.face(hip-spread+Vector3.BACK*.43,hip+spread+Vector3.BACK*.43,
		hip+spread-Vector3.BACK*.43,hip-spread-Vector3.BACK*.43,Buildings.STONE,IRON,F.STONEWORK)
	var step := (.92-bottom)/12
	b.box(center+Vector3.UP*(bottom+.92)*.5,Vector3(width-.04,.92-bottom,.68),IRON)
	for i: int in 12:
		var row := center+Vector3.UP*(bottom+(i+.5)*step)
		var split := width*(.40 if i%2 else .60)
		for side: float in [-1,1]:
			var w := split if side < 0 else width-split
			var tint := Color("a77461").darkened(b.rng.randf_range(.0,.21))
			b.box(row+Vector3.RIGHT*side*(width-w)*.5,Vector3(w-.016,step-.018,.73),tint,F.STONEWORK)
	b.box(center+Vector3.UP*.96,Vector3(width+.17,.126,.86),Buildings.STONE,F.STONEWORK)
	for i: int in (2 if twin else 1):
		var flue := center+Vector3((i-.5)*.54 if twin else 0.0,1.19,0)
		b.box(flue,Vector3(.37,.39,.41),Color("8a4e37"),F.CLAY)
		b.box(flue+Vector3.UP*.18,Vector3(.455,.113,.49),Color("b96e53"),F.CLAY)
		b.box(flue+Vector3.UP*.237,Vector3(.307,.012,.34),Buildings.DARK)
