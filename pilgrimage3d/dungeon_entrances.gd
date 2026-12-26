extends RefCounted
## Roadside landmarks. All masonry and joinery share a mesh. Light-bearing
## recesses have their own unlit surface so the route can be read at dusk.
const State = preload("res://core/state.gd")
const Story = preload("res://story/story.gd")
static var _story := Story.new()
const WINCH := Vector3(-0.85,4.20,0.57)
const PULLEY_BOTTOM:=3.143
const SHAFT_START:=-1.55
const ROOF:=AABB(Vector3(-2.35,2.51,-1.74),Vector3(4.7,2.40,2.65))
const LEFT_WALL:=AABB(Vector3(-2.96,-.1,-1.86),Vector3(1.98,3.29,2.93))
const RIGHT_WALL:=AABB(Vector3(.98,-.1,-1.86),Vector3(1.98,3.29,2.93))
const WEIGHT_Y := 1.12
const HALF_GAUGE := preload("res://pilgrimage3d/dungeon_dressing.gd").HALF_GAUGE
const TIE_SPACING := .29
const FIRST_TREAD := Vector3(0,.09,.152)
const STEP := Vector3(0,-.039,.31)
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
# End offsets (rock, lamp) for the rails and the two shoulders, in order.
var _written:=Vector2i.ZERO
var _ends:Array[Vector2i]=[]
static var _stone_mat: StandardMaterial3D
static var _light_mat: StandardMaterial3D
static var _veil: Shader

static func make(anchor: Dictionary, s: State) -> Node3D:
	var craft := new()
	return craft._landmark(anchor,s)

# Eye and feet already share the coordinate frame of the local track.
# A cut removes only the obstructing shoulder and its overhead beam.
# Keep the lit wall on the far side, and never remove the track or shutter.
static func passage_view(root:Node3D,eye:Vector3,feet:Vector3)->void:
	if not root.has_meta("entrance") and root.get_child_count()>0:
		root=root.get_child(0) as Node3D
	if root==null or not root.has_meta("sections"):return
	var choice:=0
	if root.get_meta("open",false):
		var head:=feet+Y*1.73
		var belt:=feet+Y*.89
		if LEFT_WALL.intersects_segment(eye,belt)!=null or LEFT_WALL.intersects_segment(eye,head)!=null:
			choice=2
		elif RIGHT_WALL.intersects_segment(eye,belt)!=null or RIGHT_WALL.intersects_segment(eye,head)!=null:
			choice=3
		elif ROOF.intersects_segment(eye,head)!=null:
			choice=1
	if root.get_meta("section",0)==choice:return
	root.set_meta("section",choice)
	var shell:=root.get_child(0) as MeshInstance3D
	shell.mesh=root.get_meta("sections")[choice]
	(root.get_node("WindingWheel") as Node3D).visible=choice==0
	for part:String in ["Counterweight","LiftRope"]:
		(root.get_node(part) as Node3D).visible=choice!=2

# SurfaceTool emits non-indexed triangles with shared materials. Preserve
# the entrance draw budget and avoid rebuilding geometry during an orbit.
func _section(source:ArrayMesh,omit:int)->ArrayMesh:
	var section:=ArrayMesh.new()
	for i in source.get_surface_count():
		var arrays:=source.surface_get_arrays(i)
		# These solid-color surfaces have no normal maps. Discard the
		# renderer-generated tangent buffer from the uncut mesh.
		arrays[Mesh.ARRAY_TANGENT]=null
		var first:=_ends[0][i] if omit==2 else _ends[2][i]
		var last:=_ends[1][i] if omit==2 else first
		var stop:=_ends[1][i] if omit==3 else _ends[2][i]
		for key:int in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR]:
			var cut:Variant=arrays[key].slice(0,mini(first,stop))
			if last<stop:cut.append_array(arrays[key].slice(last,stop))
			arrays[key]=cut
		section.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		section.surface_set_material(i,source.surface_get_material(i))
	return section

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
		if not open and index==0:passage_view(root,Vector3.ZERO,Vector3.ZERO)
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
	(root.get_node("LiftRope") as Node3D).scale.y = PULLEY_BOTTOM-load_height-0.29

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
	if not _ends.is_empty():
		shell.name="Adit"
		root.set_meta("sections",[mesh,_section(mesh,1),_section(mesh,2),_section(mesh,3)])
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
	if mine:(root.get_node("Shutter") as Node3D).scale=Vector3(1.78,1.49,1.)
	# Seat each arrow on its own tread or iron tie plate.
	for i:int in 2:
		var center := _tie(7+i)+Y*.049 if mine else FIRST_TREAD+STEP*(i+1)+Y*.054
		var p := center-Z*.107
		for d:float in [-1.0,1.0]:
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
	_part(root,"LiftRope",Vector3(WINCH.x-.51,PULLEY_BOTTOM,WINCH.z))

func _arc_hub() -> void:
	for i:int in 8:
		var a := PI*i/4.0
		_arc(Z*.034,.063,.086,.15,a,a+PI/4,IRON)
	_box(Z*.091,Vector3(.139,.139,.107),GOLD,PI*.25)

func _tri(a:Vector3,b:Vector3,c:Vector3,tint:Color,lit:bool=false) -> void:
	var face := (b-a).cross(c-a)
	if face.length_squared() < 0.000000001:
		return
	if lit:_written.y+=3
	else:_written.x+=3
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

# A full-height timber entrance. The rails continue into the actual
# inclined gallery, with no far wall or forced perspective.
func _gallery(side:float)->void:
	_box(Vector3(side*1.58,1.54,-.755),Vector3(.16,3.08,1.59),Color("#44353a"))
	for n:int in 3:
		var z := -.22-.60*n
		var x := side*1.362
		var timber:=Color("#895334").lerp(Color("#372d35"),n*.33)
		_box(Vector3(x,1.515,z),Vector3(.212,3.03,.184),timber)
		for h:float in [.18,.60,2.06,2.82]:
			_box(Vector3(x,h,z),Vector3(.242,.082,.208),IRON)
			_box(Vector3(x-side*.124,h,z),Vector3(.009,.039,.044),GOLD)
		# A glass-fronted lamp facing both inward and down the track.
		var lamp:=Vector3(x-side*.112,1.78,z+.108)
		_box(lamp,Vector3(.159,.284,.167),IRON)
		_box(lamp+Z*.090,Vector3(.115,.174,.019),_fire.darkened(n*.15),0,true)
		_box(lamp-side*X*.083,Vector3(.017,.174,.115),_fire.darkened(n*.15),0,true)
		for h:float in [-.112,.112]:
			_box(lamp+Y*h,Vector3(.182,.034,.183),GOLD.darkened(.22))
	# Jagged flanks extend slightly past the join to close the outer seams.
	for n:int in 3:
		_rock(Vector3(side*2.044,-.128,-1.415+.54*n),.526,3.43-.21*n)
	_rock(Vector3(side*1.837,1.98,-.746),.486,1.57)

func _canopy()->void:
	# Match the shaft's clear wall height and shallow pitched crown.
	for sign_x:float in [-1.,1.]:
		var slope:=sign_x*-.236
		_box(Vector3(.75*sign_x,3.37,-.777),Vector3(1.57,.19,1.56),OAK.darkened(.41),slope)
		for i:int in 3:
			var z:float=-.22-.6*i
			_box(Vector3(.75*sign_x,3.185,z),Vector3(1.57,.215,.19),OAK.darkened(.11*i),slope)
			_box(Vector3(1.11*sign_x,2.846,z),Vector3(.155,.685,.18),OAK.darkened(.11*i),sign_x*.79)
		for i:int in 3:
			_rock(Vector3(sign_x*(.331+.659*i),3.32-.115*i,-.922),.482,1.00-.104*i)
	for i:int in 5:
		_rock(Vector3((i-2)*.67,2.984,-.164),.515,1.05-absf(i-2)*.126)
	_box(Vector3(0,2.992,.21),Vector3(3.29,.23,.39),OAK.lightened(.1))
	_box(Vector3(0,3.09,.22),Vector3(3.29,.047,.398),OAK.lightened(.27))
	_box(Vector3(0,3.042,.445),Vector3(.585,.48,.099),IRON)
	for sign_x:float in [-1.,1.]:
		_box(Vector3(sign_x*.029,3.051,.507),Vector3(.03,.435,.027),GOLD,sign_x*.76)
		_box(Vector3(-sign_x*.096,3.175,.517),Vector3(.196,.05,.026),Color("fecc72"),sign_x*.76)
		_box(Vector3(sign_x*1.067,2.717,.234),Vector3(.143,.817,.221),OAK.darkened(.19),sign_x*.75)
	_headframe()

func _grade(z:float) -> float:
	return -.022*smoothstep(1.02,1.9,z)

func _tie(index:int) -> Vector3:
	var z := -1.465+TIE_SPACING*index
	return Vector3(0,.044+_grade(z),z)

# Keep both rails parallel through the gallery. Only the camera supplies
# perspective. Adjacent segments share the same height at each joint.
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
		var tie := _tie(i)
		var z := tie.z
		var fade := smoothstep(-1.58,.44,z)
		var timber := Color("#18131f").lerp(Color("#815037"),fade)
		var steel := Color("#2d3046").lerp(Color("#b5b5ab"),fade)
		_box(tie,Vector3(HALF_GAUGE*2+.425,.062,.158),timber.darkened(.092*(i%3)))
		if i in [7,8]:
			_box(tie+Y*.038,Vector3(.49,.014,.248),IRON)
		var z0 := z-TIE_SPACING*.5
		var z1 := z+TIE_SPACING*.5
		for d:float in [-1.0,1.0]:
			var from := Vector3(HALF_GAUGE*d,.136+_grade(z0),z0)
			var to := Vector3(HALF_GAUGE*d,.136+_grade(z1),z1)
			var lip := X*.039
			_quad(from-lip,to-lip,to+lip,from+lip,steel)
			for edge:float in [-1.0,1.0]:
				_quad(from+lip*edge,to+lip*edge,to+lip*edge-Y*.067,from+lip*edge-Y*.067,steel.darkened(.41))
			if i==12:
				_quad(to-lip,to-lip-Y*.067,to+lip-Y*.067,to+lip,steel.darkened(.3))
			_box(tie+Vector3((HALF_GAUGE+.059)*d,.041,0),Vector3(.043,.037,.05),IRON)
			if i>=7:
				var pebble := Vector3((HALF_GAUGE+.311+_rng.randf_range(.0,.275))*d,-.028,z)
				_facet(pebble,.098,.044,.093,_stone.darkened(.19),false,5)

# Broken beds thin into scree, so the visible margins are still walkable.
func _scarps(side:float) -> void:
	for n:int in 4:
		var pos := Vector3((2.008+.052*n)*side,.019+.361*n,-.73+.092*n)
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
		var start := Vector3(side*(1.736+.096*n),.416+n*.147,.598-.106*n)
		var end := start+X*side*.243+Y*.268-Z*.188
		_quad(start,end,end+X*.036,start+X*.019,_stone.lightened(.32))
	for i:int in 8:
		var p := Vector3(side*_rng.randf_range(1.684,2.52),-.056,_rng.randf_range(-.079,.735))
		_facet(p,_rng.randf_range(.076,.235),.046,_rng.randf_range(.105,.292),_stone.darkened(.069*(i%4)),false,5)

func _adit() -> void:
	_stone=Color("#66616b")
	_box(Vector3(0,-.021,SHAFT_START*.5),Vector3(3.,.055,-SHAFT_START),Color("#473942"))
	_track()
	_ends.append(_written)
	for sign_x:float in [-1.,1.]:
		_gallery(sign_x)
		_scarps(sign_x)
		var x:=1.382*sign_x
		_box(Vector3(x,1.485,.205),Vector3(.269,2.97,.318),OAK,sign_x*.033)
		for j:int in 3:
			_box(Vector3(x+sign_x*.052*(j-1),1.50,.369),Vector3(.018,2.87,.013),OAK.darkened(.27),sign_x*.033)
		for y:float in [.18,.48,1.77,2.708]:
			var px:=x+sign_x*(1.485-y)*.033
			_box(Vector3(px,y,.205),Vector3(.301,.085,.328),IRON)
			_box(Vector3(px,y,.385),Vector3(.048,.048,.037),GOLD,.3)
		_box(Vector3(sign_x*1.09,1.36,.38),Vector3(.56,.073,.35),IRON)
		var lamp:=Vector3(sign_x*1.055,1.376,.485)
		_lantern(lamp)
		_box(lamp+Y*.669,Vector3(.044,.433,.041),IRON)
		_box(lamp+Y*.842-Z*.147,Vector3(.118,.113,.431),OAK)
		_facet(lamp-.022*Y,.137,.138,.037,GOLD,false,7)
		_facet(lamp+Y*.252,.143,.144,.035,GOLD,false,7)
		_box(lamp+Y*.135+Z*.089,Vector3(.053,.134,.031),Color("#fff7c1"),0,true)
		var upright:=Vector3(sign_x*1.634,1.352,.274)
		_box(upright,Vector3(.149,2.797,.167),OAK.lightened(.17),-.112*sign_x)
		for step:int in 3:
			_box(upright+Vector3(.094*sign_x*(step-1),.841*(step-1),0.),Vector3(.19,.096,.195),IRON,-sign_x*.112)
		_facet(Vector3(sign_x*1.719,.12,.638),.079,.0,.48,Color("72e6bc"),true,5,.1*sign_x)
		_ends.append(_written)
	_canopy()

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
	_box(Vector3(WINCH.x-.51,1.654,.418),Vector3(.115,2.855,.071),IRON)
	_box(Vector3(WINCH.x-.51,PULLEY_BOTTOM,.517),Vector3(.231,.134,.193),GOLD.darkened(.22))
	# Ochre bedrock is capped in pockets of moss and flinty quartz.
	for i:int in 11:
		var v := Vector3(.167+i*.084,3.566-0.042*i,.012+.12*sin(i*1.3))
		_facet(v,.154,.102,.137,MOSS.darkened(.1*(i%4)),false,5)
	for i:int in 5:
		var angle := i*.638
		var p := Vector3(1.765+.075*cos(angle),1.083+.084*sin(angle),.274)
		_facet(p,.098,.004,.69-.052*i,Color("#7ed6bf").darkened(.084*i),false,5,.124*(2-i))
	for x:float in [.409,.649,.903]:
		_box(Vector3(x,2.988,.423),Vector3(.042,.147,.053),IRON)
		_box(Vector3(x,2.988,.466),Vector3(.044,.045,.041),GOLD,.74)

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
		_box(FIRST_TREAD+i*STEP,Vector3(1.52+i*.15,.10,.318),_stone.lightened(.03*i))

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
