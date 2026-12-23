extends RefCounted
## Roadside landmarks. All masonry and joinery share a mesh. Light-bearing
## recesses have their own unlit surface so the route can be read at dusk.
const State = preload("res://core/state.gd")
const Story = preload("res://story/story.gd")
static var _story := Story.new()
const WINCH := Vector3(-0.535,3.40,0.57)
const WEIGHT_Y := 1.12
const STONES := ["746966","647363","734439","547178","ab7853","584b70","86838f"]
const FIRES := ["ffd170","96f4a0","ff8143","67eef5","ffc370","cf95ff","fff3a5"]
const OAK := Color("874729")
const IRON := Color("363441")
const GOLD := Color("d99a48")
const DARK := Color("161426")
const MOSS := Color("627535")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
var _stone := Color.WHITE
var _fire := Color.WHITE
var _rng := RandomNumberGenerator.new()
var _relief := SurfaceTool.new()
var _lit := SurfaceTool.new()
var _lights := false
static var _stone_mat: StandardMaterial3D
static var _light_mat: StandardMaterial3D
static var _veil: Shader

static func make(anchor: Dictionary, s: State) -> Node3D:
	var craft := new()
	return craft._landmark(anchor,s)

static func sync(node:Node3D, anchor:Dictionary, s:State) -> void:
	if not anchor.kind in ["rift","gate","shadow","dungeon"]:
		return
	if not node.has_meta("entrance") and node.get_child_count() > 0:
		node = node.get_child(0) as Node3D
	if node == null or not node.has_meta("entrance"):
		return
	if anchor.kind=="dungeon":
		_sync_passage(node,anchor,s)
		return
	if anchor.kind == "gate" and node.get_meta("open") != (int(anchor.region)<s.unlocked):
		var replacement := make(anchor,s)
		# Keep the registered cutaway instances alive while the bars dissolve.
		for index in node.get_child_count():
			var original := node.get_child(index) as MeshInstance3D
			var fresh := replacement.get_child(index) as MeshInstance3D
			original.mesh = fresh.mesh
			original.material_override = fresh.material_override
		node.set_meta("open",replacement.get_meta("open"))
		node.set_meta("still",replacement.get_meta("still"))
		replacement.free()
	var quiet:bool = s.flags.get("reduced",false)
	if node.get_meta("still") != quiet:
		var veil := node.get_node_or_null("Veil") as MeshInstance3D
		if veil:
			(veil.material_override as ShaderMaterial).set_shader_parameter("motion",0.0 if quiet else (-1.35 if anchor.kind=="shadow" else 1.15))
		node.set_meta("still",quiet)

static func _sync_passage(root:Node3D, a:Dictionary, s:State) -> void:
	# Read the same arrival and faction rules used when interacting. Optional
	# expeditions need region access but do not depend on a story briefing.
	var index:int = root.get_meta("passage")
	var open := int(a.get("region",0))<=s.unlocked
	if index<7:
		open = open and s.story.has("arrivals") and _story._prepared(s,index)
	var quiet:bool = s.flags.get("reduced",false)
	if not root.has_meta("open") or root.get_meta("open")!=open:
		root.set_meta("open",open)
		(root.get_node("Shutter") as Node3D).visible = not open
		(root.get_node("Approach") as Node3D).visible = open
	if index!=0:
		return
	# A reversing winch pays out exactly as much rope as the load travels.
	# The deeper lift runs a longer stroke after the first gate is passed.
	var arc := 0.0
	if open and not quiet:
		arc = sin(s.elapsed*1.53)*(0.92 if s.unlocked>0 else 0.54)
	(root.get_node("WindingWheel") as Node3D).rotation.z = arc
	var load_height := WEIGHT_Y-0.51*arc
	(root.get_node("Counterweight") as Node3D).position.y = load_height
	(root.get_node("LiftRope") as Node3D).scale.y = 2.33-load_height-0.29

func _landmark(a:Dictionary, s:State) -> Node3D:
	var root := Node3D.new()
	root.set_meta("entrance",true)
	root.set_meta("still",bool(s.flags.get("reduced",false)))
	var region := clampi(int(a.get("region",0)),0,6)
	_stone = Color(STONES[region])
	_fire = Color(FIRES[region])
	_rng.seed = str(a.id).hash()
	_relief.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lit.begin(Mesh.PRIMITIVE_TRIANGLES)
	match str(a.kind):
		"dungeon":
			var index := int(str(a.id).trim_prefix("dungeon"))
			root.set_meta("passage",index)
			if index == 0:
				_adit()
			else:
				_vault(index)
		"ruin":
			_memorial(region)
		"gate":
			var free := region < s.unlocked
			root.set_meta("open",free)
			_fire = Color("8bffd4") if free else Color("ff7956")
			_gate(region,free)
			_portal(root,Vector3(0,1.235,-.125),Vector2(1.56,2.44),false,s.flags.get("reduced",false))
		"shadow","rift":
			_fire = Color("d69fff") if a.kind == "shadow" else Color("62f9e5")
			_rift(root,a.kind == "shadow",s.flags.get("reduced",false))
		_:
			return root
	if not _stone_mat:
		_stone_mat = StandardMaterial3D.new()
		_stone_mat.vertex_color_use_as_albedo = true
		_stone_mat.vertex_color_is_srgb = true
		_stone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_stone_mat.roughness = 0.88
		_light_mat = _stone_mat.duplicate()
		_light_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh := ArrayMesh.new()
	_relief.set_material(_stone_mat)
	_relief.commit(mesh)
	if _lights:
		_lit.set_material(_light_mat)
		_lit.commit(mesh)
	var shell := MeshInstance3D.new()
	shell.mesh = mesh
	root.add_child(shell)
	if a.kind=="dungeon":
		_passage(root,a.id=="dungeon0")
		_sync_passage(root,a,s)
	return root

func _part(root:Node3D, label:String, origin:Vector3, lit:bool=false) -> void:
	var target := _lit if lit else _relief
	target.set_material(_light_mat if lit else _stone_mat)
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = target.commit()
	part.position = origin
	if lit:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(part)
	target.begin(Mesh.PRIMITIVE_TRIANGLES)

func _passage(root:Node3D, mine:bool) -> void:
	# New batches only for the pieces changing visibility or rotating.
	_relief.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lit.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i:int in 7:
		_box(Vector3((i-3)*.203,1.00,-.06),Vector3(.187,1.85,.085),OAK.darkened(0.28+0.07*(i%3)) if mine else IRON)
	for h:float in [0.32,1.55]:
		_box(Vector3(0,h,.014),Vector3(1.44,.104,.085),IRON)
	for d:float in [-1.0,1.0]:
		_box(Vector3(0,.92,.089),Vector3(.105,1.728,.075),GOLD.darkened(.12),d*.831)
		for h:float in [.32,1.55]:
			_box(Vector3(.63*d,h,.091),Vector3(.072,.072,.04),GOLD,PI*.25)
	_box(Vector3(0,.94,.145),Vector3(.41,.41,.091),IRON,PI*.25)
	_box(Vector3(0,.94,.202),Vector3(.299,.299,.042),Color("#d75030"),PI*.25)
	_box(Vector3(0,.94,.236),Vector3(.208,.061,.046),Color("#ffe4a8"))
	_part(root,"Shutter",Vector3.ZERO)
	# A pair of inset threshold arrows points into the usable passage.
	for i:int in 2:
		for d:float in [-1.0,1.0]:
			var p := Vector3(0,.175,.525+i*.30)
			var tip := p+Vector3(.237*d,0,.143)
			_quad(p,p+Z*.071,tip+Z*.071,tip,_fire,true)
	_part(root,"Approach",Vector3.ZERO,true)
	if not mine:
		return
	for i:int in 16:
		var a := i*TAU/16
		_arc(Vector3.ZERO,.42,.115,.134,a,a+TAU/16,GOLD.darkened(.05*(i%3)))
		_arc(-Z*.176,.417,.069,.27,a,a+TAU/16,Color("#8f6042").darkened(.117*(i%3)))
		_arc(-Z*.339,.433,.094,.081,a,a+TAU/16,IRON)
		if i%4==0:
			_box(Y.rotated(Z,a)*.467+Z*.112,Vector3(.047,.066,.052),Color("#ffc862"),a)
		_arc(Z*.076,.454,.043,.021,a,a+TAU/16,IRON)
		if i%2==0:
			_box(Y.rotated(Z,a)*.23,Vector3(.058,.44,.082),OAK.lightened(.21),a)
		_box(Y.rotated(Z,a)*.534,Vector3(.079,.083,.112),IRON,a)
	_arc_hub()
	_part(root,"WindingWheel",WINCH)
	_box(Vector3.ZERO,Vector3(.261,.496,.236),IRON)
	for h:float in [-.19,0.0,.19]:
		_box(Y*h,Vector3(.291,.057,.263),GOLD.darkened(.16))
	_box(Y*.272,Vector3(.122,.097,.14),GOLD)
	_part(root,"Counterweight",Vector3(WINCH.x-.51,WEIGHT_Y,WINCH.z))
	_box(-Y*.5,Vector3(.031,1,.036),Color("#cb9756"))
	_part(root,"LiftRope",Vector3(WINCH.x-.51,2.33,WINCH.z))

func _arc_hub() -> void:
	for i:int in 8:
		var a := PI*i/4.0
		_arc(Z*.034,.063,.086,.15,a,a+PI/4,IRON)
	_box(Z*.091,Vector3(.139,.139,.107),GOLD,PI*.25)

func _tri(a:Vector3,b:Vector3,c:Vector3,tint:Color,lit:bool=false) -> void:
	var face := (b-a).cross(c-a)
	if face.length_squared() < 0.000000001:
		return
	var target := _lit if lit else _relief
	_lights = _lights or lit
	target.set_normal(face.normalized())
	target.set_color(tint)
	target.add_vertex(a)
	target.add_vertex(c)
	target.add_vertex(b)

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color,lit:bool=false) -> void:
	_tri(a,b,c,tint,lit)
	_tri(a,c,d,tint,lit)

func _box(p:Vector3,d:Vector3,tint:Color,angle:float=0.0,lit:bool=false) -> void:
	var x := X.rotated(Z,angle)*0.5*d.x
	var y := Y.rotated(Z,angle)*0.5*d.y
	var z := Z*0.5*d.z
	for i:float in [-1.0,1.0]:
		var side := p+z*i
		_quad(side-x*i-y,side+x*i-y,side+x*i+y,side-x*i+y,tint,lit)
		side = p+x*i
		_quad(side+z*i-y,side-z*i-y,side-z*i+y,side+z*i+y,tint.darkened(.14),lit)
		side = p+y*i
		_quad(side-x+z*i,side+x+z*i,side+x-z*i,side-x-z*i,tint.lightened(.08),lit)

# A tapered shaft, adaptable to lanterns, crystal points and splintering columns.
func _facet(p:Vector3,lo:float,hi:float,h:float,tint:Color,lit:bool=false,n:int=7,lean:float=0.0) -> void:
	var crown := p+Y*h+X*lean
	for j:int in n:
		var a := X.rotated(Y,j*TAU/n)
		var b := X.rotated(Y,(j+1)*TAU/n)
		var dye := tint.darkened(0.065*(j%3))
		_quad(p+lo*a,p+lo*b,crown+hi*b,crown+hi*a,dye,lit)
		_tri(crown,crown+hi*a,crown+hi*b,tint,lit)
		_tri(p,p+lo*b,p+lo*a,tint.darkened(.2),lit)

func _rock(p:Vector3,r:float,h:float) -> void:
	var tint := _stone.lerp(IRON,_rng.randf_range(0.05,.52))
	var skew := _rng.randf_range(-.28,.28)*r
	_facet(p,r,r*.87,h*.59,tint,false,6,skew)
	_facet(p+Y*h*.59+X*skew,r*.87,r*.39,h*.41,tint.lightened(.11),false,6,-skew*.5)

func _arc(p:Vector3,r:float,w:float,depth:float,first:float,last:float,tint:Color,lit:bool=false) -> void:
	var a := X.rotated(Z,first)
	var b := X.rotated(Z,last)
	var lo := p+a*r
	var hi := p+b*r
	var outer_a := lo+a*w
	var outer_b := hi+b*w
	var z := Z*depth*.5
	_quad(lo+z,outer_a+z,outer_b+z,hi+z,tint,lit)
	_quad(lo-z,hi-z,outer_b-z,outer_a-z,tint,lit)
	_quad(outer_a+z,outer_a-z,outer_b-z,outer_b+z,tint.lightened(.08),lit)
	_quad(lo-z,lo+z,hi+z,hi-z,tint.darkened(.18),lit)
	_quad(lo-z,outer_a-z,outer_a+z,lo+z,tint.darkened(.12),lit)
	_quad(hi+z,outer_b+z,outer_b-z,hi-z,tint.darkened(.12),lit)

func _arch(p:Vector3,r:float,width:float,count:int,damaged:bool=false) -> void:
	for i:int in count:
		if damaged and i>=3 and i<count-1:
			continue
		var key := i*2+1==count
		var block := _stone.lightened(.28 if key else _rng.randf_range(.0,.15))
		var rim := width*(1.22 if key else _rng.randf_range(.91,1.09))
		_arc(p,r,rim,.59 if key else .49,i*PI/count+.009,(i+1)*PI/count-.009,block)
		_arc(p+.265*Z,r,.042,.05,i*PI/count+.013,(i+1)*PI/count-.013,GOLD.darkened(.21))

func _portal_shadow(p:Vector3,r:float) -> void:
	_box(Vector3(0,p.y*.5,p.z-.03),Vector3(r*2,p.y,.05),DARK)
	for i:int in 18:
		_tri(p,p+X.rotated(Z,PI*i/18)*r,p+X.rotated(Z,PI*(i+1)/18)*r,DARK)

func _lantern(p:Vector3) -> void:
	_facet(p-Y*.03,.124,.13,.075,IRON)
	_facet(p+Y*.046,.091,.092,.22,_fire,true,6)
	_facet(p+Y*.27,.145,.058,.117,IRON)
	for j:int in 4:
		_box(p+Y*.161+X.rotated(Y,j*PI*.5)*.102,Vector3(.017,.24,.017),GOLD)
	_facet(p+Y*.39,.027,.027,.085,GOLD)

# Crosscut gallery. The timber sets become narrower and colder under the
# overhang. Separate depths give the shaft parallax even at low camera pitch.
func _gallery() -> void:
	_box(Vector3(0,0.97,-1.66),Vector3(1.64,2.02,.16),Color("#070b19"))
	_box(Vector3(0,.021,-.646),Vector3(1.5,.04,1.84),Color("#14111d"))
	for side:float in [-1.0,1.0]:
		_box(Vector3(.795*side,1,-.807),Vector3(.131,2.17,1.67),Color("#2b2632"))
		for n:int in 3:
			var z := -.29-.525*n
			var x := side*(.632-.085*n)
			var high := 1.81-.222*n
			var timber := Color("#754934").lerp(Color("#131527"),n*.39)
			var iron := Color("#45414a").darkened(.125*n)
			_box(Vector3(x,high*.5,z),Vector3(.104,high,.124),timber,side*.039)
			_box(Vector3(x*.5,high,z),Vector3(absf(x)+.132,.126,.126),timber)
			_box(Vector3(x*.79,high-.178,z+.06),Vector3(.071,.424,.073),timber.lightened(.06),side*.773)
			for y:float in [.257,high-.31]:
				_box(Vector3(x+side*(high*.5-y)*.039,y,z),Vector3(.137,.06,.149),iron)
			# Small amber shaft lamps are inset, leaving the landing clear.
			var lamp := Vector3(x*.822,high*.7,z+.082)
			_box(lamp,Vector3(.104,.177,.1),iron)
			_box(lamp+.059*Z,Vector3(.061,.11,.046),Color("#ffc26d").darkened(.245*n),0,true)
			_box(lamp+Y*.168,Vector3(.019,.229,.021),iron)
		# Cover the back of the tunnel and tie the entry to the crown.
		_rock(Vector3(.958*side,-.13,-1.035),.5,2.74)
		_rock(Vector3(.554*side,-.096,-1.812),.51,2.36)
		_rock(Vector3(.728*side,1.838,-.727),.55,1.11)
	_rock(Vector3(0,1.737,-1.076),.764,1.39)
	_rock(Vector3(.327,1.92,-.672),.59,1.45)

# Steel rail heads grow dull inside the mine. A stepped roadbed and iron
# tie plates carry the route past the sill into the opening, not a dark decal.
func _track() -> void:
	# Dense dark ballast under the sleepers, thinning to sandy shale.
	for n:int in 7:
		var z := .16+n*.312
		var shade := Color("#3e3131").lerp(Color("#947552"),n*.135)
		_box(Vector3(0,.012,z),Vector3(1.196,.037,.318),shade)
		for side:float in [-1.0,1.0]:
			for j:int in 3:
				var edge := Vector3(side*(.517+j*.087),.013,z+(j-1)*.096)
				_tri(edge-.062*X+.106*Z,edge+.113*X+.039*Y,edge-.042*X-.106*Z,shade.darkened((n+j)%4*.067))
	for i:int in 13:
		var z := -1.465+.29*i
		var fade := smoothstep(-1.58,.44,z)
		var gauge := .23+.146*fade
		var timber := Color("#18131f").lerp(Color("#815037"),fade)
		var steel := Color("#2d3046").lerp(Color("#b5b5ab"),fade)
		var lower := -.022 if z>1.31 else 0.0
		_box(Vector3(0,.044+lower,z),Vector3(gauge*2+.425,.062,.158),timber.darkened(.092*(i%3)),.0)
		for d:float in [-1.0,1.0]:
			var g0 := .23+.146*smoothstep(-1.58,.44,z-.145)
			var g1 := .23+.146*smoothstep(-1.58,.44,z+.145)
			var from := Vector3(g0*d,.136+lower,z-.145)
			var to := Vector3(g1*d,.136+lower,z+.145)
			var lip := X*.039
			_quad(from-lip,to-lip,to+lip,from+lip,steel)
			for edge:float in [-1.0,1.0]:
				_quad(from+lip*edge,to+lip*edge,to+lip*edge-Y*.067,from+lip*edge-Y*.067,steel.darkened(.41))
			_box(Vector3((gauge+.059)*d,.085+lower,z),Vector3(.043,.037,.05),IRON)
			if i>=7:
				var pebble := Vector3((gauge+.311+_rng.randf_range(.0,.275))*d,-.028,z)
				_facet(pebble,.098,.044,.093,_stone.darkened(.19),false,5)

# Broken beds thin into scree, so the visible margins are still walkable.
func _scarps(side:float) -> void:
	for n:int in 4:
		var pos := Vector3((1.36+.052*n)*side,.019+.361*n,-.73+.092*n)
		var depth := .87-.084*n
		var seam := _stone.lerp(Color("#645047"),n*.173)
		_facet(pos,depth*.89,depth*.77,.382,seam,false,7,-.148*side)
		_facet(pos+Y*.339-X*.104*side,depth*.811,depth*.782,.069,seam.lightened(.21),false,7,-.041*side)
		for j:int in 4:
			var lip := pos+Vector3((.397-.079*n)*side,.407,j*.165-.291)
			var green := MOSS.darkened(j*.102)
			_facet(lip,.109,.067,.047,green,false,5)
	# Thin diagonal seams break up the rock flanks beside the posts.
	for n:int in 4:
		var start := Vector3(side*(1.09+.096*n),.416+n*.147,.598-.106*n)
		var end := start+X*side*.243+Y*.268-Z*.188
		_quad(start,end,end+X*.036,start+X*.019,_stone.lightened(.32))
	for i:int in 8:
		var p := Vector3(side*_rng.randf_range(1.23,2.14),-.056,_rng.randf_range(-.079,.735))
		_facet(p,_rng.randf_range(.076,.235),.046,_rng.randf_range(.105,.292),_stone.darkened(.069*(i%4)),false,5)

func _adit() -> void:
	_stone=Color("#66616b")
	_gallery()
	_track()
	for sign_x:float in [-1.0,1.0]:
		_scarps(sign_x)
		for i:int in 4:
			_rock(Vector3(sign_x*(1.0+.17*(i%2)),-.06,-.36+i*.25),.38+.084*(i%2),2.44-i*.5)
		for i:int in 5:
			_facet(Vector3(sign_x*_rng.randf_range(.74,1.46),0,_rng.randf_range(.45,1.24)),_rng.randf_range(.1,.27),.056,_rng.randf_range(.12,.36),_stone.lightened(i*.037),false,5)
		_box(Vector3(.779*sign_x,1.07,.205),Vector3(.225,2.2,.305),OAK,sign_x*.048)
		for j:int in 3:
			_box(Vector3((.764+.053*j)*sign_x,1.07,.364),Vector3(.018,1.97,.013),OAK.darkened(.27),sign_x*.048)
		for y:float in [.18,.48,1.77,2.03]:
			var x := sign_x*(.83-y*.048)
			_box(Vector3(x,y,.205),Vector3(.26,.085,.328),IRON)
			_box(Vector3(x,y,.385),Vector3(.043,.043,.037),GOLD,.3)
		_box(Vector3(sign_x*.552,1.806,.234),Vector3(.103,.71,.204),OAK.darkened(.19),sign_x*.75)
		_box(Vector3(sign_x*.795,1.21,.41),Vector3(.278,.073,.46),IRON)
		var lamp := Vector3(sign_x*.795,1.193,.627)
		_lantern(lamp)
		_box(lamp+Y*.669,Vector3(.044,.433,.041),IRON)
		_box(lamp+Y*.842-Z*.147,Vector3(.118,.113,.431),OAK)
		_facet(lamp-.022*Y,.137,.138,.037,GOLD,false,7)
		_facet(lamp+Y*.252,.143,.144,.035,GOLD,false,7)
		_box(lamp+Y*.135+Z*.089,Vector3(.053,.134,.031),Color("#fff7c1"),0,true)
		var upright := Vector3(sign_x*.996,.91,.334)
		_box(upright,Vector3(.105,1.895,.144),OAK.lightened(.17),-.152*sign_x)
		for step:int in 3:
			var angle := sign_x*.15
			_box(upright+Vector3(.083*sign_x*(step-1),.538*(step-1),.0),Vector3(.157,.096,.195),IRON,-angle)
	for i:int in 5:
		_rock(Vector3((i-2)*.44,1.955,-.14),.476,1.04-absf(i-2)*.16)
	_box(Vector3(0,2.132,.21),Vector3(2.226,.23,.39),OAK.lightened(.1))
	_box(Vector3(0,2.23,.22),Vector3(2.25,.047,.398),OAK.lightened(.27))
	_box(Vector3(0,2.202,.445),Vector3(.585,.48,.099),IRON)
	# Crossed bronze picks, a lantern and vein crystals frame the threshold.
	for sign_x:float in [-1.0,1.0]:
		_box(Vector3(sign_x*.029,2.211,.507),Vector3(.03,.435,.027),GOLD,sign_x*.76)
		_box(Vector3(-sign_x*.096,2.335,.517),Vector3(.196,.05,.026),Color("fecc72"),sign_x*.76)
		_facet(Vector3(sign_x*1.17,.12,.638),.079,.0,.48,Color("72e6bc"),true,5,.1*sign_x)
	_headframe()

func _headframe() -> void:
	# The raised headframe breaks up the ridge silhouette. All cables pass
	# behind the two mobile meshes, on the same plane as the winding groove.
	for side:float in [-1.0,1.0]:
		_box(WINCH+Vector3(side*.326,-.46,-.252),Vector3(.131,1.706,.18),OAK,side*.411)
		_box(WINCH+Vector3(side*.316,-.46,-.155),Vector3(.026,1.578,.016),GOLD.darkened(.25),side*.411)
		_box(WINCH+Vector3(side*.51,-.558,-.067),Vector3(.032,1.13,.036),Color("#4f3928"))
		_box(WINCH+Vector3(side*.415,-.091,-.304),Vector3(.138,.203,.143),IRON)
	_box(WINCH-Z*.222,Vector3(1.205,.176,.227),OAK.darkened(.25))
	_box(WINCH+Vector3(0,-.72,-.228),Vector3(1.265,.092,.23),OAK)
	_box(WINCH+Vector3(0,-.663,-.221),Vector3(1.359,.038,.227),GOLD.darkened(.22))
	# Narrow steel guide behind the load, capped with a rope cleat.
	_box(Vector3(-1.045,1.168,.418),Vector3(.115,1.861,.071),IRON)
	_box(Vector3(-1.045,2.328,.517),Vector3(.231,.134,.193),GOLD.darkened(.22))
	# Ochre bedrock is capped in pockets of moss and flinty quartz.
	for i:int in 11:
		var v := Vector3(.167+i*.084,2.736-0.042*i,.012+.12*sin(i*1.3))
		_facet(v,.154,.102,.137,MOSS.darkened(.1*(i%4)),false,5)
	for i:int in 5:
		var angle := i*.638
		var p := Vector3(1.145+.075*cos(angle),1.083+.084*sin(angle),.274)
		_facet(p,.098,.004,.69-.052*i,Color("#7ed6bf").darkened(.084*i),false,5,.124*(2-i))
	for x:float in [.409,.649,.903]:
		_box(Vector3(x,2.128,.423),Vector3(.042,.147,.053),IRON)
		_box(Vector3(x,2.128,.466),Vector3(.044,.045,.041),GOLD,.74)

func _vault(index:int) -> void:
	# Optional sites have their own geology even when they share a region.
	match index:
		7: _stone = Color("#655a50")
		8: _stone = Color("#49665e")
		9:
			_stone = Color("#557d98")
			_fire = Color("#bdefff")
		10:
			_stone = Color("#6e6290")
			_fire = Color("#dbb3ff")
		11: _stone = Color("#675a68")
		12: _stone = Color("#8e8a77")
	var spring := Vector3(0,1.44,.05)
	_portal_shadow(spring-Z*.204,.79)
	_arch(spring,.76,.287,11)
	for sign_x:float in [-1.0,1.0]:
		var x := sign_x*.89
		for j:int in 5:
			_box(Vector3(x,.146+j*.289,.04),Vector3(.32,.279,.53),_stone.lightened((j%2)*.08))
		_box(Vector3(x,.14,.035),Vector3(.54,.28,.71),_stone)
		_box(Vector3(x,1.44,.05),Vector3(.42,.113,.65),_stone.lightened(.18))
		_lantern(Vector3(x,1.44,.338))
		_rock(Vector3(x*1.28,0,-.23),.41,.825)
		for j:int in 3:
			var p := Vector3(x*1.14+j*.12*sign_x,.24,.27)
			if index in [1,8,10]:
				_facet(p,.113,.006,.46-j*.108,_fire,true,5,.12*sign_x)
			elif index in [2,4,7,11]:
				_rock(p,.2,.68-j*.16)
			else:
				_facet(p,.069,.005,.485-j*.08,MOSS,false,5,.22*sign_x)
		_crest(index,sign_x)
	_facet(Vector3(0,2.2,.411),.15,0,.21,_fire,true,5)
	_facet(Vector3(0,1.99,.411),0,.15,.21,_fire,true,5)
	for i:int in 3:
		_box(Vector3(0,.09-i*.039,.152+i*.31),Vector3(1.52+i*.15,.10,.318),_stone.lightened(.03*i))

func _crest(index:int, side:float) -> void:
	# Give each family a readable top profile without adding draw calls.
	match index:
		1,8:
			# A forked, overgrown crown.
			_box(Vector3(side*.49,2.43,.05),Vector3(.134,.96,.182),OAK,-side*.58)
			for j:int in 4:
				var p := Vector3(side*(.28+.131*j),2.19+.184*j,.10)
				_facet(p,.114,.009,.371,MOSS.lightened(.08*j),false,5,side*(.37 if j%2==0 else -.126))
		3,9,10:
			# Fluted tide crystals, frost spires and amethyst.
			for j:int in 3:
				var p := Vector3(side*(.115+.216*j),2.346-.092*j,.035)
				_facet(p,.134,.006,.676-.132*j,_fire.darkened(.17*j),false,5,side*(.05+.073*j))
				_facet(p,.158,.144,.102,GOLD,false,5)
		5,7,11:
			# A pair of broken crescent horns framing an empty sky.
			for j:int in 5:
				var a := -.46+j*.303
				var left := a if side>0 else PI-a-.295
				_arc(Vector3(0,2.645,.032),.414,.175-.026*j,.234,left,left+.295,_stone.lightened(.085*j))
		_:
			for j:int in 3:
				_box(Vector3(side*(.19+.17*j),2.51-.051*j,.046),Vector3(.083,.433-.121*j,.107),GOLD,side*.153)

func _gate(region:int,free:bool) -> void:
	var spring := Vector3(0,1.71,0)
	_arch(spring,.764,.353,9)
	for sign_x:float in [-1.0,1.0]:
		var x := .929*sign_x
		for j:int in 4:
			_box(Vector3(x,j*.42+.21,0),Vector3(.4,.401,.56),_stone.darkened(.16*(j%2)))
		for y:float in [.13,.37,1.47,1.68]:
			_box(Vector3(x,y,0),Vector3(.507,.125,.643),GOLD.darkened(.26))
		_box(Vector3(x,.926,.31),Vector3(.121,.96,.12),IRON)
		_box(Vector3(x,.926,.383),Vector3(.04,.81,.032),_fire,0,true)
		_facet(Vector3(x,1.74,0),.208,.012,.56,GOLD,false,5,.22*sign_x)
		if not free:
			for j:int in 3:
				_facet(Vector3((.125+j*.231)*sign_x,.058,-.08),.053,.051,2.023,IRON,false,5)
			_box(Vector3(0,.955,.025),Vector3(.08,1.866,.081),GOLD.darkened(.17),sign_x*.962)
		_box(Vector3(sign_x*.18,2.674,.348),Vector3(.113,.567,.124),GOLD,sign_x*.503)
	for i:int in region+1:
		_box(Vector3((i-region*.5)*.129,.1,.52),Vector3(.076,.13,.076),_fire,PI*.25,true)
	_box(Vector3(0,2.54,.444),Vector3(.32,.32,.128),IRON,PI*.25)
	_box(Vector3(0,2.54,.524),Vector3(.176,.176,.08),_fire,PI*.25,true)

func _memorial(region:int) -> void:
	_arch(Vector3(0,1.33,-.22),.65,.28,9,true)
	for sign_x:float in [-1.0,1.0]:
		for j:int in (4 if sign_x>0 else 3):
			_box(Vector3(.78*sign_x,j*.332+.167,-.22),Vector3(.31,.312,.47),_stone.lightened((j%2)*.1))
		for j:int in 5:
			_rock(Vector3(sign_x*(.57+.129*j),.011,_rng.randf_range(-.2,.46)),.176,.13+.12*(j%2))
	_box(Vector3(0,.097,.118),Vector3(1.18,.215,.887),_stone)
	_box(Vector3(0,.264,.118),Vector3(.956,.16,.679),_stone.lightened(.1))
	_box(Vector3(0,.866,.047),Vector3(.603,1.055,.315),_stone)
	_box(Vector3(0,1.404,.047),Vector3(.426,.426,.315),_stone,PI*.25)
	_box(Vector3(0,1.113,.215),Vector3(.235,.235,.04),GOLD.darkened(.1),PI*.25)
	_box(Vector3(0,1.113,.244),Vector3(.139,.139,.023),_fire,PI*.25,true)
	for j:int in 4:
		_box(Vector3(0,.575+.093*j,.213),Vector3(.214+.059*((j+region)%3),.019,.018),IRON)
	_lantern(Vector3(-.352,.354,.34))
	for i:int in 7:
		_facet(Vector3(.27+.061*i,.05,.514),.045,0,.345-.05*(i%3),MOSS,false,4,.13)

func _rift(root:Node3D,shadow:bool,quiet:bool) -> void:
	var center := Vector3(0,1.39,0)
	for j:int in 16:
		var a := j*TAU/16
		var width := .19 if j%4 else .32
		_arc(center,1.022,width,.254,a+.026,a+.366,_stone)
		_arc(center+Z*.132,1.086,.053,.019,a+.08,a+.305,_fire,true)
		_arc(center,.89,.03,.04,a,a+.402,_fire,true)
	_box(Vector3(0,.09,0),Vector3(1.93,.186,.718),_stone)
	for sign_x:float in [-1.0,1.0]:
		for j:int in 3:
			_facet(Vector3((.74+.194*j)*sign_x,.024,.186),.181,.015,1.14-.18*j,_stone.darkened(.42),false,6,.252*sign_x)
	_portal(root,center,Vector2(1.969,1.969),shadow,quiet)

func _portal(root:Node3D,center:Vector3,span:Vector2,shadow:bool,quiet:bool) -> void:
	var disk := MeshInstance3D.new()
	disk.name = "Veil"
	var face := QuadMesh.new()
	face.size = span
	disk.mesh = face
	disk.position = center
	if not _veil:
		_veil = Shader.new()
		_veil.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 shade : source_color;
uniform float motion;
void fragment(){
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if(r > 1.0){discard;}
	float a = atan(p.y, p.x + 0.00001);
	float t = TIME * motion;
	float eddy = sin(4.0*a + r * 14.0 - t + 0.67 * sin(6.0*a - t * 0.8));
	float light = 0.03 + smoothstep(0.0, 1.0, r)*(0.16 + 0.12 * eddy);
	light += 0.54 * pow(max(eddy,0.0), 6.0) * r;
	light += 0.4*smoothstep(0.79,1.0,r);
	ALBEDO = mix(vec3(0.025,0.011,0.052),shade,light);
}
"""
	var material := ShaderMaterial.new()
	material.shader = _veil
	material.set_shader_parameter("shade",_fire)
	material.set_shader_parameter("motion",0.0 if quiet else (-1.35 if shadow else 1.15))
	disk.material_override = material
	disk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disk)
