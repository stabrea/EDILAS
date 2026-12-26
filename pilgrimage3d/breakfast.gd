extends Node3D
## A folding shelf on the front edge of Haven's stove. All transforms come
## from the saved start time, including the food in flight and the pour.
const State = preload("res://core/state.gd")
const Morning = preload("res://journey/haven_day.gd")
const Batch = preload("res://pilgrimage3d/prop_batch.gd")
const Dishes = preload("res://pilgrimage3d/kitchen_dishes.gd")
const Motion = preload("res://pilgrimage3d/kitchen_motion.gd")
const POT := Vector3(.09,1.157,.055)
const BOARD := Vector3(.208,.895,.491)
const BOWL := Vector3(-.315,.855,.432)
const HANDLE := Vector3(-.252,-.015,.042)
const STEEL := Color("a7b9c2")
const BRASS := Color("edb055")
const WALNUT := Color("7e452a")
const SOUP := Color("ca521c")
const UP := Vector3.UP
var _board: MeshInstance3D
var _knife: MeshInstance3D
var _ladle: MeshInstance3D
var _scoop: MeshInstance3D
var _bowl: MeshInstance3D
var _portion: MeshInstance3D
var _broth: MeshInstance3D
var _stream: MeshInstance3D
var _roots: Array[MeshInstance3D] = []
var _steam: Steam

# Reuse the kitchen's pooled ribbons and bubbling surface without opening
# the recipe interface, provisioning its furniture or changing its camera.
class Steam extends "res://pilgrimage3d/kitchen_scene.gd":
	func attach(bowl: MeshInstance3D, center: Vector3) -> void:
		name = "PotSteam"
		_plate = bowl
		_pot = center
		_mist.vertex_color_use_as_albedo = true
		_mist.vertex_color_is_srgb = true
		_mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mist.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_part("Vapour",_steam)
		show()

	func simmer(t: float) -> void:
		var frame := floori(t*24.)
		if frame == _frame: return
		_frame = frame
		_simmer(t,smoothstep(3.3,4.,t)-smoothstep(6.,8.,t),t>10.)

func _init() -> void:
	name = "Breakfast"
	position = Vector3(4,0,-3)
	hide()

func _part(label: String, mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	add_child(part)
	return part

func _build() -> void:
	var m := Batch.new()
	m.box(Vector3(0,.834,.495),Vector3(1.132,.042,.238),WALNUT)
	for x: float in [-.409,.409]:
		m.tube(Vector3(x,.591,.393),Vector3(x,.819,.571),.021,.016,STEEL,7)
		m.pot(Vector3(x,.835,.614),Vector3(.013,.013,.007),BRASS,7)
	# Slot for the cleaver, just clear of the board.
	m.box(Vector3(.498,.899,.474),Vector3(.089,.088,.177),Color("542d23"))
	m.box(Vector3(.498,.943,.474),Vector3(.009,.003,.149),Color("241613"))
	_part("HingedShelf",m.timber.finish())
	m = Batch.new()
	m.box(Vector3.DOWN*.02,Vector3(.405,.04,.205),Color("d19a62"))
	for i in 10:
		m.box(Vector3(.131*cos(i*2.),.0002,.052*sin(i)),Vector3(.001,.0006,.051+.007*i),Color("bb8555"),UP*(.52*sin(i)))
	m.tube(HANDLE+Vector3.RIGHT*.063,HANDLE-Vector3.RIGHT*.072,.018,.015,WALNUT)
	m.tube(HANDLE-Vector3.RIGHT*.07,HANDLE-Vector3.RIGHT*.078,.018,.019,BRASS)
	_board = _part("MapleBoard",m.timber.finish())
	for i in 5:
		m = Batch.new()
		var radius := .034-.002*i
		m.tube(Vector3.LEFT*.026,Vector3.RIGHT*.026,radius-.002,radius,Color("f4731b"),12)
		for side: float in [-1.,1.]:
			m.tube(Vector3.RIGHT*.026*side,Vector3.RIGHT*.0264*side,radius*.62,radius*.61,Color("ffb846"),10)
		_roots.append(_part("Root%d"%i,m.timber.finish()))
	m = Batch.new()
	m.tube(Vector3(0,0,-.092),Vector3(0,0,.071),.016,.013,WALNUT)
	m.tube(Vector3(0,0,-.083),Vector3(0,0,-.067),.019,.019,BRASS)
	m.box(Vector3(0,-.026,-.139),Vector3(.007,.078,.129),STEEL)
	m.box(Vector3(0,-.067,-.139),Vector3(.004,.006,.129),Color("effcff"))
	_knife = _part("Cleaver",m.timber.finish())
	_broth = _part("Simmer",Motion.mesh("broth"))
	_broth.position = POT
	m = Batch.new()
	Dishes._ceramic(m,true)
	_bowl = _part("JadeBowl",m.timber.finish())
	_bowl.position = BOWL
	_bowl.scale = Vector3(.383,.62,.383)
	m = Batch.new()
	Dishes._stock(m,false)
	Dishes._broth(m,false)
	_portion = _part("BreakfastStew",m.timber.finish())
	_steam = Steam.new()
	add_child(_steam)
	_steam.attach(_bowl,POT)
	_tools()

func _tools() -> void:
	var m := Batch.new()
	m.tube(Vector3.ZERO,Vector3.BACK*.28,.009,.012,BRASS,8)
	m.tube(Vector3.BACK*.27,Vector3.BACK*.445,.016,.014,WALNUT,10)
	for d: float in [.275,.425]:
		m.tube(Vector3.BACK*d,Vector3.BACK*(d+.012),.017,.017,BRASS,10)
	_ladle = _part("Ladle",m.timber.finish())
	m = Batch.new()
	m.timber.loft([[-.046,.021,.022,0,0],[-.03,.056,.057,0,0],
		[.002,.066,.068,0,0],[.007,.066,.068,0,0],[.007,.059,.061,0,0],
		[-.024,.048,.048,0,0],[-.04,.019,.018,0,0]],BRASS,16)
	_scoop = _part("Dipper",m.timber.finish())
	m = Batch.new()
	m.pot(Vector3.ZERO,Vector3(.06,.012,.061),SOUP,12)
	m.pot(Vector3(.022,.009,0),Vector3(.021,.011,.021),Dishes.HONEY,8)
	m.pot(Vector3(-.016,.013,.015),Vector3(.018,.005,.009),Dishes.LEAF,6)
	var contents := _part("Spoonful",m.timber.finish())
	contents.reparent(_scoop,false)
	m = Batch.new()
	m.tube(Vector3.ZERO,Vector3.DOWN,.017,.009,SOUP,9)
	_stream = _part("Pour",m.timber.finish())

func _board_at(t: float) -> Transform3D:
	var slide := smoothstep(2.45,3.23,t)-smoothstep(3.76,4.39,t)
	var tip := smoothstep(3.08,3.49,t)-smoothstep(3.71,4.02,t)
	var center := BOARD+Vector3(-.084*slide,.43*slide,.026*slide-.18*tip)
	return Transform3D(Basis(Vector3.RIGHT,-.68*tip),center)

func _cut(t: float) -> void:
	_board.transform = _board_at(t)
	for i in _roots.size():
		var root := _roots[i]
		var release := 3.28+.045*i
		var glide := smoothstep(release-.20,release,t)
		var fall := maxf(0.,t-release)
		root.visible = fall<.24
		if not root.visible: continue
		var separate := smoothstep(.96+i*.42,1.13+i*.42,t)
		var start := Vector3(.104-i*.052+.016*(4-i)*separate,.034-.002*i,-.115*glide)
		# A released slice keeps its launch velocity as the board tips back.
		var frame := _board_at(release) if fall>0. else _board.transform
		root.position = frame*start+Vector3(-.13*fall,-4.905*fall*fall,-.58*fall)
		root.rotation = Vector3(frame.basis.get_euler().x,fall*10.,fall*13.+.14*separate)
		root.visible = fall==0. or root.position.y>POT.y-.034
	# Each cut lands on the board before the blade moves to the next slice.
	var stroke := clampf((t-.96)/.42,0.,3.)
	var cycle := fposmod(stroke,1.)
	var lift := sin(PI*cycle)
	var cut := floorf(stroke)+smoothstep(.24,.75,cycle)
	var active := smoothstep(.47,.96,t)-smoothstep(2.22,2.86,t)
	_knife.position = Vector3(.498,.959,.613).lerp(BOARD+Vector3(.078-.052*cut,.07+.115*lift,.131),active)
	_knife.position.y += .173*sin(PI*active)
	_knife.rotation.x = .145*lift

func _serve(t: float) -> void:
	var arc := TAU*2.*smoothstep(5.,8.53,t)
	var mixing := smoothstep(4.87,5.51,t)-smoothstep(8.,8.56,t)
	var carry := smoothstep(8.57,9.58,t)-smoothstep(10.54,11.47,t)
	var tip := smoothstep(9.55,9.98,t)-smoothstep(10.29,10.62,t)
	var full := smoothstep(9.82,10.44,t)
	_broth.rotation.y = -arc*.77
	var rest := POT+Vector3(.193,-.019,.098)
	var dip := POT+Vector3(.129*cos(arc),-.035+.019*sin(2.*arc),.082+.104*sin(arc))
	var start := rest.lerp(dip,mixing)
	var end := BOWL+Vector3(.016,.364,0)
	_ladle.position = start.lerp(end,carry)+UP*.136*sin(PI*carry)
	var axis := Vector3(.126,.201,.264).lerp(Vector3(.311,.123,.116),carry).normalized()
	var across := axis.cross(UP).normalized()
	_ladle.basis = Basis(axis,tip*1.33)*Basis(across,axis.cross(across),axis)
	_scoop.position = _ladle.position
	_scoop.basis = Basis(axis,tip*1.33)
	_scoop.get_child(0).visible = t>8.21 and t<10.36
	_portion.visible = full>0.
	_portion.position = BOWL+UP*(full-1.)*.048
	_portion.scale = _bowl.scale*Vector3(.62+.38*full,1.,.62+.38*full)
	var flow := smoothstep(9.72,9.91,t)-smoothstep(10.27,10.46,t)
	_stream.visible = flow>0.
	if _stream.visible:
		var lip := _scoop.position+_scoop.basis*across*.059
		var reach := lip.y-(BOWL.y+.029+.048*full)
		_stream.position = lip-UP*reach*smoothstep(10.31,10.46,t)
		_stream.scale = Vector3(flow,reach*flow,flow)

func _pose(hero: Node3D,t: float) -> void:
	hero.rotation.y = PI
	hero._weapon.hide()
	var posture := smoothstep(0.,.44,t)-smoothstep(11.54,12.,t)
	var serving := smoothstep(8.48,9.58,t)-smoothstep(10.45,11.47,t)
	hero._body.rotation.x = (.232+.024*sin(4.*t))*posture
	hero._body.rotation.y = (-.119+.35*serving)*posture
	hero._head.rotation.x = .36*posture
	hero._head.rotation.y = (-.19+.46*serving)*posture
	var local: Transform3D = hero._body.global_transform.affine_inverse()*global_transform
	var swap := smoothstep(4.38,4.98,t)
	var target := _knife.position.lerp(_ladle.transform*(Vector3.BACK*.35),swap)
	target.y += .078*sin(PI*swap)
	var knife_axis := Basis(Vector3.UP,PI)*Basis(Vector3.RIGHT,-_knife.rotation.x)
	var wrist := knife_axis.slerp(_ladle.basis,swap)
	local.basis = local.basis.orthonormalized()
	hero._reach_food(0,local*target,local.basis*wrist,posture)
	var right := hero._hands[0] as MeshInstance3D
	right.set_blend_shape_value(0,1.-posture+.72*sin(PI*swap))
	var hold := smoothstep(.04,.46,t)-smoothstep(4.41,4.96,t)
	var left := hero._hands[1] as MeshInstance3D
	left.set_blend_shape_value(0,hold)
	if hold>0.:
		var grip := local*(_board.transform*HANDLE)
		hero._reach_food(1,grip,(local.basis*_board.basis*Basis(UP,-PI*.5)).orthonormalized(),hold)

func sync(s: State,hero: Node3D,reduced: bool) -> void:
	if not Morning.at_home(s):
		hide()
		return
	var t := Morning.elapsed(s,"stir_start")
	if t>Morning.SIMMER:
		hide()
		return
	if not _board: _build()
	show()
	if reduced: t = 11.5 if t>=10. else 5.
	_cut(t)
	_serve(t)
	_steam.simmer(t)
	_pose(hero,t)
