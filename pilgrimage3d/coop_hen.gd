extends MeshInstance3D
## A single articulated neck on the stationary coop. The game clock,
## feed and nest belong to the record. A paused world stops the peck.
const State=preload("res://core/state.gd")
const Ink=preload("res://pilgrimage3d/figure_mesh.gd")
const Batch=preload("res://pilgrimage3d/prop_batch.gd")
const WHEAT:=Color("e8c088")
const SNOW:=Color("fff0ca")
const SORREL:=Color("a7532a")
const RED:=Color("a32b2f")
const FLINT:=Color("27313d")
const GLINT:=Color("ebac48")
static var _skull:ArrayMesh
var _phase:=0.0
var _world:WeakRef
var _fed:=false
var _still:=false

static func nest(m:Batch,fed:bool)->void:
	var b:=m.timber
	# The breast feathers widen toward the front of the nest. The tail
	# emerges above the folded wings and into the shadow under the eaves.
	b.loft([[.414,.081,.116,-.116,.029],[.434,.128,.169,-.117,.024],
		[.497,.132,.184,-.113,.014],[.54,.12,.165,-.115,.009],
		[.587,.075,.129,-.118,-.017],[.599,.03,.044,-.119,-.017]],WHEAT,9)
	for s:float in [-1.,1.]:
		for i:int in 5:
			var p:=Vector3(-.117+s*(.117-i*.009),.515+i*.01,.083-i*.022)
			b.ell(p,Vector3(.026,.057,.093+i*.006),SORREL.lerp(WHEAT,.15*i),Vector3(.25+i*.051,s*.06,0),6)
		for i:int in 3:
			var start:=Vector3(-.116+s*.026,.543,-.084)
			b.tube([start,start+Vector3(.024*i*s,.072,-.061),start+Vector3(.041*i*s,.15-i*.022,-.117)],
				[.021,.027,.003],FLINT.lerp(Color("24555b"),.3*i),5)
	if fed:
		for i:int in 5:
			var crumb:=Vector3(-.188+.025*i,.43,.237+.023*sin(5.0*i))
			b.ell(crumb,Vector3(.016,.008,.013),Color("eb8239"),Vector3.ZERO,5)

static func skull()->ArrayMesh:
	if _skull:return _skull
	var m:=Ink.new()
	m.tube([Vector3(0,-.025,-.015),Vector3(0,.037,.014),Vector3(0,.084,.025)],
		[.099,.077,.058],SNOW,9)
	m.oval(Vector3(0,.097,.035),Vector3(.068,.064,.080),"f5d8a1",8,5)
	for i:int in 4:
		var p:=Vector3(0,.142,.079-i*.025)
		m.tube([p,p+Vector3(0,.031,0),p+Vector3(0,.061-i*.006,-.006)],
			[.016,.014,.002],RED,5)
	for s:float in [-1.,1.]:
		var point:=Vector3(.053*s,.104,.079)
		m.oval(point,Vector3.ONE*.015,"692830",6,3)
		m.oval(point+Vector3(.007*s,0,.006),Vector3.ONE*.011,"1c161f",6,3)
		m.oval(point+Vector3(.014*s,.004,.009),Vector3.ONE*.003,"fff5d9",4,2)
		m.tube([Vector3(.013*s,.073,.107),Vector3(.015*s,.046,.105),Vector3(.013*s,.032,.106)],
			[.012,.014,.002],RED,5)
	m.tube([Vector3(0,.091,.094),Vector3(0,.091,.128),Vector3(0,.069,.160)],[.031,.018,.002],GLINT,6)
	m.rod(Vector3(0,.071,.095),Vector3(0,.068,.151),.018,.002,"ae5b25",5)
	_skull=m.finish()
	return _skull

func configure(s:State,cell:Vector2i,fed:bool)->void:
	mesh=skull()
	name="Hen"
	position=Vector3(-.142,.541,.133)
	_phase=posmod(cell.x*17+cell.y*47,149)*.083
	_world=weakref(s)
	_fed=fed
	_still=s.flags.get("reduced",false)
	pose(0.0 if _still else s.elapsed)

func _ready()->void:
	set_process(not _still)

func _process(_dt:float)->void:
	var s:=_world.get_ref() as State
	if not s:
		set_process(false)
		return
	pose(s.elapsed)

func pose(t:float)->void:
	t+=_phase
	var pulse:=fposmod(t,5.2)
	var peck:=maxf(0.0,1.0-absf(pulse-.54)*3.8)
	if _fed:peck=maxf(peck,1.0-absf(pulse-1.41)*4.1)
	var lower:=smoothstep(0.0,1.0,peck)
	rotation=Vector3(.048*sin(3.1*t)+1.14*lower,.48*sin(2.08*t)*(1.0-lower),.075*sin(3.4*t))
