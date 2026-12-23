extends Node3D
## Low-floor electric shuttle. Local x=0 is the boarding threshold.
const Batch = preload("res://pilgrimage3d/arena_grounds_batch.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const IVORY := Color("efe7cd")
const MARINE := Color("06716d")
const AQUA := Color("60d0b4")
const TRIM := Color("15222b")
const GLASS := Color("244557")
const RUBBER := Color("171822")
const ALLOY := Color("a4b3bb")
const GOLD := Color("ffb748")
const WHITE := Color("e2fdff")
const TAIL := Color("ff433c")

static var _parts: Dictionary = {}
var _doors: Array[Node3D] = []
var _axles: Array[Node3D] = []

func _init() -> void:
	_assemble("Coach",self,_body)
	for side: int in [-1,1]:
		var leaf := Node3D.new()
		leaf.name = "AftDoor" if side<0 else "FrontDoor"
		add_child(leaf)
		_doors.append(leaf)
		_assemble("Slider",leaf,_door)
	for x: float in [-4.68,-1.24]:
		var axle := Node3D.new()
		axle.name = "RearAxle" if x< -2.0 else "FrontAxle"
		axle.position = Vector3(x,.36,0)
		add_child(axle)
		_axles.append(axle)
		_assemble("Axle",axle,_axle)
	drive(0.0)

func _assemble(key: String,host: Node3D,build: Callable) -> void:
	if not _parts.has(key):
		var kit := Batch.new()
		build.call(kit)
		_parts[key] = kit.bake(true)
	for layer: ArrayMesh in _parts[key]:
		if layer.get_surface_count()==0: continue
		var mesh := MeshInstance3D.new()
		mesh.mesh = layer
		if layer!=_parts[key][0]:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.add_child(mesh)

func drive(t: float) -> void:
	var phase := fposmod(t+9.0,18.0)-9.0
	var run := maxf(absf(phase)-3.1,0.0)
	position = Vector3(signf(phase)*run*run*.96,0,-6.65)
	for axle in _axles:
		axle.rotation.z = -position.x/.36
	var slide := 1.0-smoothstep(2.5,3.03,absf(phase))
	var lift := 1.0-smoothstep(2.99,3.1,absf(phase))
	for i in 2:
		_doors[i].position = Vector3((2*i-1)*(.313+.627*slide),0,.992+.058*lift)

# Each ring starts at the left edge of the passenger side and returns to
# the right edge. Leave the middle open all the way down to the step.
func _profile(h: float,w: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	for corner in 4:
		var pivot := Vector3(-5.67 if corner<2 else 1.09,h,.73 if corner in [0,3] else -.73)
		for j in 6:
			var angle := (corner+j*.2)*PI*.5
			points.append(pivot+Vector3(-sin(angle),0,cos(angle))*(w-.73))
	return points

func _body(k: Batch) -> void:
	var last := _profile(.14,.93)
	for band: Array in [
		[.245,1.,TRIM],[.80,1.,MARINE],[.84,1.,AQUA],[.98,1.,IVORY],
		[2.30,1.,TRIM],[2.395,.995,MARINE],[2.485,.965,IVORY],[2.53,.896,IVORY]
	]:
		var row := _profile(band[0],band[1])
		for j in row.size()-1:
			k.quad(last[j+1],last[j],row[j],row[j+1],band[2])
		if row[0].y<2.31:
			for edge: int in [0,-1]:
				var a := last[edge]
				var b := row[edge]
				var jamb := -.626 if edge==0 else .626
				var c := Vector3(jamb,b.y,b.z)
				var d := Vector3(jamb,a.y,a.z)
				if edge==0: k.quad(a,d,c,b,band[2])
				else: k.quad(d,a,b,c,band[2])
		else:
			k.quad(last[0],last[-1],row[-1],row[0],band[2])
		last=row
	for i in last.size():
		k.tri(Vector3(-2.29,2.53,0),last[(i+1)%last.size()],last[i],IVORY)
	k.box(Vector3(-2.29,.187,-.17),Vector3(6.97,.14,1.45),TRIM)
	k.box(Vector3(0,.04,.697),Vector3(1.28,.08,.644),TRIM)
	k.glow(Vector3(0,.083,.971),Vector3(1.23,.015,.064),GOLD)
	k.box(Vector3(0,1.19,.23),Vector3(1.42,2.27,.06),GLASS)
	for side: int in [-1,1]:
		k.box(Vector3(side*.637,1.17,.63),Vector3(.034,2.25,.69),TRIM)
		k.tube(Vector3(side*.566,.12,.746),Vector3(side*.566,2.29,.746),.024,.024,GOLD,7)
		k.glow(Vector3(side*.482,1.26,.271),Vector3(.044,1.75,.024),WHITE)
		for axle: float in [-4.68,-1.24]:
			_arch(k,Vector3(axle,.36,side*.916),side)
		for n in 4:
			_window(k,Vector3(-5.026+1.236*n,1.656,side*1.007),X*.579,Z*side,n)
		if side<0:
			_window(k,Vector3(.255,1.656,-1.007),X*.79,-Z,0)
		else:
			_window(k,Vector3(.858,1.656,1.007),X*.169,Z,0)
		for i in 3:
			var mark := Vector3(-3.748+.21*i,.564,side*1.013)
			var diagonal := (X*.094+Y*.155)
			k.quad(mark-diagonal-X*.057,mark-diagonal+X*.057,mark+diagonal+X*.057,mark+diagonal-X*.057,IVORY)
		for x: float in [-5.56,-3.09,-.683,.845]:
			k.glow(Vector3(x,.352,side*1.01),Vector3(.086,.039,.014),GOLD)
	# Wraparound windscreen with twin wiper blades and recessed lamps.
	_window(k,Vector3(1.369,1.535,0),-Z*.704,X,1)
	for side: int in [-1,1]:
		var p := Vector3(1.366,.527,side*.566)
		k.box(p,Vector3(.029,.245,.322),TRIM)
		k.glow(p+X*.021+Y*.026,Vector3(.02,.076,.263),WHITE)
		k.glow(p+X*.021-Y*.066,Vector3(.02,.027,.242),AQUA)
		k.glow(Vector3(-5.947,.573,side*.631),Vector3(.024,.377,.126),TAIL)
		var base := Vector3(1.392,1.028,side*.32)
		k.beam(base,base+Y*.172+Z*.166,.012,TRIM)
		k.beam(base+Y*.159-Z*.114,base+Y*.18+Z*.36,.015,RUBBER)
		var hinge := Vector3(1.017,2.262,side*.975)
		var tip := hinge+X*.223+Z*side*.152
		k.tube(hinge,tip,.032,.029,TRIM,6)
		k.timber.ell(tip-Y*.125,Vector3(.071,.177,.081),TRIM,Vector3.ZERO,8)
	k.box(Vector3(1.369,.278,0),Vector3(.038,.13,1.32),TRIM)
	k.box(Vector3(1.394,.298,0),Vector3(.021,.117,.389),GOLD)
	_display(k,Vector3(1.382,2.153,0),-Z,X)
	_display(k,Vector3(-1.34,1.925,1.037),X,Z)
	_roof(k)

func _door(k: Batch) -> void:
	k.box(Y*1.187,Vector3(.623,2.235,.051),TRIM)
	k.box(Y*.372+Z*.029,Vector3(.553,.536,.013),MARINE)
	k.box(Y*1.463+Z*.029,Vector3(.531,1.51,.013),GLASS)
	k.box(Y*1.77+Z*.039,Vector3(.52,.618,.01),Color("426b7c"))
	k.box(Y*.885+Z*.039,Vector3(.526,.057,.01),IVORY)
	k.box(Y*.171+Z*.039,Vector3(.479,.031,.013),AQUA)

func _axle(k: Batch) -> void:
	for side: int in [-1,1]:
		_wheel(k,Z*side*.916,side)

func _wheel(k: Batch,p: Vector3,side: int) -> void:
	var out := Z*side
	k.tube(p-out*.097,p+out*.096,.36,.36,RUBBER,18)
	k.tube(p+out*.096,p+out*.116,.36,.318,RUBBER,18)
	k.tube(p+out*.116,p+out*.123,.226,.218,ALLOY,16)
	k.tube(p+out*.123,p+out*.139,.093,.079,TRIM,10)
	for j in 8:
		var hole := p+out*.125+(Y*cos(j*PI*.25)+X*sin(j*PI*.25))*.151
		k.quad(hole-X*.032-Y*.037,hole+X*.032-Y*.037,hole+X*.032+Y*.037,hole-X*.032+Y*.037,TRIM)

func _arch(k: Batch,p: Vector3,side: int) -> void:
	var out := Z*side
	for j in 10:
		var a := X.rotated(Z,PI*j*.1)
		var b := X.rotated(Z,PI*(j+1)*.1)
		var face := p+out*.101
		k.quad(face+a*.361,face+a*.418,face+b*.418,face+b*.361,TRIM)

func _window(k: Batch,p: Vector3,u: Vector3,n: Vector3,index: int) -> void:
	var h := .472 if n==X else .557
	var v := Y*h
	k.quad(p-u-v,p+u-v,p+u+v,p-u+v,GLASS)
	var q := p+n*.004
	k.quad(q-u-v*.34,q+u-v*.16,q+u+v,q-u+v,Color("416077"))
	q+=n*.004
	var d := u*(.136+.15*index)
	k.quad(q-u+d+v,q-u+d-u*.123-v*.321,q-u+d+u*.42-v*.28,q-u+d+u*.542+v,Color("52788b"))
	q+=n*.004
	k.lit.quad(q-u+v*.848,q+u+v*.848,q+u+v*.91,q-u+v*.91,Color("e7cc96"))
	if n!=X:
		for i in 2:
			var headrest := q+u*(i-.5)-Y*.398
			k.quad(headrest-u*.29-Y*.141,headrest+u*.29-Y*.141,headrest+u*.24+Y*.123,headrest-u*.24+Y*.123,TRIM)

func _roof(k: Batch) -> void:
	var base := Vector3(-3.552,2.573,0)
	k.box(base,Vector3(3.21,.108,1.487),TRIM)
	k.box(base+Y*.079,Vector3(3.126,.104,1.428),ALLOY)
	for i in 2:
		var fan := base+X*(.228-i*1.116)+Y*.134
		k.tube(fan,fan+Y*.018,.513,.502,TRIM,22)
		k.tube(fan+Y*.014,fan+Y*.042,.128,.104,ALLOY,12)
		for j in 9:
			var a := X.rotated(Y,TAU*j/9.)
			var b := a.cross(Y)
			var c := fan+Y*.025
			k.quad(c+a*.113,c+a*.465-b*.106,c+a*.457+b*.023,c+a*.106+b*.061,Color("657481"))
	for j in 9:
		k.box(base+Vector3(1.211,.14,.115*(j-4)),Vector3(.448,.031,.052),TRIM)
	k.box(Vector3(-.621,2.558,0),Vector3(1.38,.069,1.029),TRIM)
	k.box(Vector3(-.621,2.592,0),Vector3(1.199,.024,.875),GLASS)

func _display(k: Batch,p: Vector3,right: Vector3,n: Vector3) -> void:
	var u := right*.653
	var v := Y*.137
	k.quad(p-u-v,p+u-v,p+u+v,p-u+v,RUBBER)
	# The same LED matrix on the windscreen and forward side panel.
	var digits := ["75557","71222","00000","75573","55557","25755","55222"]
	for i in digits.size():
		var glyph: String = digits[i]
		for row in 5:
			var mask := glyph.substr(row,1).to_int()
			for col in 3:
				if mask & (4>>col):
					var dot := p+n*.004+right*(i*4+col-13)*.044+Y*(2-row)*.043
					var a := right*.019
					var b := Y*.018
					k.lit.quad(dot-a-b,dot+a-b,dot+a+b,dot-a+b,GOLD if i<2 else WHITE)
