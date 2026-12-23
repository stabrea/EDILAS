extends Node3D
## The Lily Ward. Each worktop belongs to an actual solid interaction tile.
## Everything else is a floor marking or a furnishing beyond the rear wall.
const State = preload("res://core/state.gd")
const Batch = preload("res://pilgrimage3d/figure_mesh.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const BRASS := "c38a41"
const SUN := "ffda89"
const PEARL := "fff3d8"
const JADE := "318789"
const DARK := "322635"
const WALNUT := "563133"
const AZURE := "163e53"
const TEAL := "145460"
const PINE := "a85832"
const CEDAR := "754028"
const WALL := "deb888"
const PLUM := "a2374c"
const LEAF := "639757"
const BEDSIDE := Vector3(-4,0,-2)
const DESK := Vector3(0,0,-3)
const LAB := Vector3(4,0,-2)
const POSTS := [BEDSIDE,DESK,LAB]
static var _parts: Dictionary[String,ArrayMesh] = {}
static var _radiant: StandardMaterial3D
var _m := Batch.new()
var _light := Batch.new()
var _rng := RandomNumberGenerator.new()
var _beams: MeshInstance3D
var _stained: MeshInstance3D
var _motes: MeshInstance3D
var _drop: MeshInstance3D
var _bubbles: MeshInstance3D
var _glow := StandardMaterial3D.new()
var _lit := StandardMaterial3D.new()
var _lamps: Array[OmniLight3D] = []
var _assembled := false

func _part(host: Node3D,id: String,at: Vector3,light:=false) -> MeshInstance3D:
	if not _parts.has(id):
		var batch := _light if light else _m
		var geometry := batch.finish()
		if light:
			if not _radiant:
				_radiant = StandardMaterial3D.new()
				_radiant.vertex_color_use_as_albedo = true
				_radiant.vertex_color_is_srgb = true
				_radiant.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				_radiant.cull_mode = BaseMaterial3D.CULL_DISABLED
			geometry.surface_set_material(0,_radiant)
		_parts[id]=geometry
	var piece := MeshInstance3D.new()
	piece.mesh=_parts[id]
	piece.name=id
	piece.position=at
	if light or id=="Floor":
		piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(piece)
	return piece

func _assemble() -> void:
	_rng.seed=72804
	if not _parts.has("Floor"): _floor()
	_part(self,"Floor",Vector3.ZERO)
	if not _parts.has("Walls"): _walls()
	_part(self,"Walls",Vector3.ZERO)
	_stained=_part(self,"StainedGlass",Vector3.ZERO,true)
	_lit = _radiant.duplicate()
	_stained.material_override=_lit
	if not _parts.has("Ward"):
		_bed()
		_counter()
		_laboratory()
	_part(self,"Ward",Vector3.ZERO)
	_part(self,"Lanterns",Vector3.ZERO,true)
	if not _parts.has("Elixir"):
		_light.oval(Vector3.ZERO,Vector3(.025,.052,.025),"87fcdb",6,4)
	_drop=_part(self,"Elixir",LAB,true)
	if not _parts.has("Bubbles"):
		for i:int in 7:
			_light.oval(Vector3(.064*sin(i*2.4),i*.023,.066*cos(i*2.4)),Vector3.ONE*.012,"ffde9b",4,3)
	_bubbles=_part(self,"Bubbles",LAB,true)
	if not _parts.has("Dust"):
		for p:Vector3 in _apertures():
			for i:int in 15:
				var v:=_ray(p)
				var k:=_rng.randf_range(.12,.82)
				var dust:=p+k*v+Vector3(_rng.randf_range(-.38,.38),_rng.randf_range(-.37,.37),_rng.randf_range(-.33,.33))
				_light.tri(dust-X*.016,dust+Y*.041,dust+X*.016,Color("fff4bc"))
	_motes=_part(self,"Dust",Vector3.ZERO,true)
	if not _parts.has("Beams"): _shafts()
	_beams=_part(self,"Beams",Vector3.ZERO,true)
	_glow=_radiant.duplicate()
	_glow.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	_beams.material_override=_glow
	for anchor:Vector3 in POSTS:
		var lamp:=OmniLight3D.new()
		lamp.omni_range=3.75
		lamp.shadow_enabled=false
		lamp.light_color=Color("8cfdf8") if anchor==LAB else Color("ffc67c")
		lamp.position=anchor+Vector3(.19,1.97,.64)
		add_child(lamp)
		_lamps.append(lamp)
	_assemble_nurse()
	_assembled=true

func sync(s:State,reduced:bool) -> void:
	if not _assembled:_assemble()
	var t:=0.0 if reduced else s.elapsed
	var daylight:=smoothstep(-.19,.34,sin((s.minute+s.clock-360.0)/720.0*PI))
	var clear:=1.0 if s.weather=="clear" else .46
	_lit.albedo_color=Color("6499ef").lerp(Color("fff7db"),daylight)
	_glow.albedo_color=Color("75baff").lerp(Color("ffe6ac"),daylight)
	_glow.albedo_color.a=(.22+.72*daylight)*clear
	_motes.visible=not reduced and daylight>.48 and clear>.7
	_motes.position=Vector3(.053*sin(.72*t),.089*sin(.94*t),.041*cos(.44*t))
	for i:int in _lamps.size():
		_lamps[i].light_energy=lerpf(1.43,.82,daylight)+.037*sin(i+4.5*t)
	var phase:=fposmod(t*.79,1.0)
	_drop.visible=not reduced and phase<.87
	_drop.position=LAB+Vector3(.342,1.307-.38*phase*phase,.168)
	_bubbles.position=LAB+Vector3(-.236,1.225+.048*sin(t*4.7),0)
	_bubbles.rotation.y=t*.78
	_nurse_pose(s,t,reduced)

func _dial(c:Vector3,r:float,width:float,tint:String) -> void:
	for i:int in 48:
		var d:=X*cos(i*TAU/48)+Z*sin(i*TAU/48)
		var e:=X*cos((i+1)*TAU/48)+Z*sin((i+1)*TAU/48)
		_m.quad(c+d*r,c+e*r,c+e*(r+width),c+d*(r+width),Color(tint))

func _floor() -> void:
	_m.box(-Y*.34,Vector3(13.59,.65,9.54),DARK)
	_m.box(-Y*.125,Vector3(13.41,.217,9.41),"55454a")
	for j:int in range(-6,7):
		for i:int in range(-8,9):
			var p:=Vector3(i*.776,0,j*.710)
			var u:=X*.381
			var v:=Z*.35
			var c:=Color("c7ac88" if (i+j)%2 else "b79d80").darkened(_rng.randf()*.08)
			if abs(i)>=7 or abs(j)>=5:c=Color("547076").darkened(_rng.randf()*.19)
			_m.quad(p-u-v,p-u+v,p+u+v,p+u-v,c)
			_m.quad(p-u+v,p+u+v,p+u+v-Z*.025,p-u+v-Z*.025,c.lightened(.16))
			if (i+j)%4==0:
				var s:=p+Vector3(.384,.003,.354)
				_m.quad(s+X*.077,s-Z*.077,s-X*.077,s+Z*.077,Color(BRASS))
	for side:int in [-1,1]:
		_m.box(X*side*5.052+Y*.005,Vector3(.046,.009,6.36),SUN)
		_m.box(Z*side*3.195+Y*.005,Vector3(10.17,.009,.053),BRASS)
		for j:int in 13:
			_m.box(Vector3(side*6.643,-.27,j*.711-4.27),Vector3(.23,.69,.702),"786557" if j%2 else "937650")
		for j:int in range(-8,9):
			_m.box(Vector3(j*.779,-.27,side*4.617),Vector3(.766,.68,.243),"806456" if j%2 else "947653")
	# Woven path and lily medallion, cut away at the exterior stair.
	_m.box(Vector3(0,.012,.74),Vector3(1.62,.011,7.18),TEAL)
	for k:int in [-1,1]:
		_m.box(Vector3(k*.742,.022,.74),Vector3(.028,.005,7.18),SUN)
		_m.box(Vector3(k*.633,.022,.74),Vector3(.104,.005,7.18),JADE)
		for i:int in 26:
			_m.box(Vector3(k*.633,.028,i*.265-2.59),Vector3(.065,.005,.065),PEARL,Y*PI/4)
	var c:=Vector3(0,.035,.134)
	_m.rod(c-Y*.011,c,1.46,1.46,AZURE,48)
	_dial(c+Y*.003,1.34,.083,JADE)
	_dial(c+Y*.005,1.395,.035,SUN)
	_dial(c+Y*.004,1.197,.018,BRASS)
	for i:int in 8:
		var a:=i*TAU/8
		var d:=X*cos(a)+Z*sin(a)
		var n:=d.cross(Y)
		var h:=c+Y*.009+d*.135
		var middle:=h+d*.505
		var tip:=h+d*.974
		_m.tri(h,middle+n*.192,tip,Color("72c3b6" if i%2 else "f5e5b3"))
		_m.tri(h,tip,middle-n*.192,Color("439090" if i%2 else "d39954"))
		_m.box(c+d*1.286+Y*.013,Vector3(.082,.009,.082),SUN,Y*(PI/4-a))
	_m.rod(c+Y*.009,c+Y*.019,.204,.204,BRASS,12)
	_m.rod(c+Y*.019,c+Y*.027,.154,.154,SUN,12)
	for i:int in 4:
		_m.box(Vector3(0,.008-i*.086,4.621+i*.263),Vector3(1.86,.193,.295),CEDAR if i%2 else PINE)
		_m.box(Vector3(0,.093-i*.086,4.757+i*.263),Vector3(1.86,.035,.025),BRASS)
	for k:int in [-1,1]:
		_m.box(Vector3(.124*k,.038,4.033),Vector3(.069,.017,.37),SUN,Y*(-k*.92))

func _apertures() -> Array[Vector3]:
	return [Vector3(-3.22,2.01,-4.53),Vector3(3.22,2.01,-4.53),Vector3(-6.53,2.01,1.36)]

func _ray(p:Vector3) -> Vector3:
	return Vector3(2.78,-1.968,.83) if p.x< -6 else Vector3(.96,-1.965,2.90)

func _shafts() -> void:
	for p:Vector3 in _apertures():
		var u:=Z if p.x< -6 else X
		var motion:=_ray(p)
		for side:float in [-1,1]:
			var head:=p+u*side*.268
			var tail:=head+motion
			var tint:=Color(1,.93,.74,.156)
			_light.quad(head-u*.199,head+u*.199,tail+u*.262,tail-u*.262,tint)
			for k:int in [-1,0,1]:
				var v:=Vector3(motion.x,0,motion.z)*.188
				var center:=tail+v*k
				_light.quad(center-u*.219-v*.46,center+u*.219-v*.46,center+u*.219+v*.46,center-u*.219+v*.46,Color(1,.9,.72,.23))

func _walls() -> void:
	for rear in [true,false]:
		var side:=X if rear else Z
		var inward:=Z if rear else X
		var angle:=0.0 if rear else PI/2
		var span:=13.48 if rear else 9.54
		var p:=-inward*(4.907 if rear else 6.907)
		_m.box(p+Y*1.435,Vector3(span,3.07,.24),WALL,Y*angle)
		_m.box(p+Y*.327+inward*.137,Vector3(span,.76,.114),TEAL,Y*angle)
		for y:float in [.097,.69,2.74,2.96]:
			_m.box(p+Y*y+inward*.176,Vector3(span,.118,.17),CEDAR,Y*angle)
			_m.box(p+Y*(y+.072)+inward*.266,Vector3(span,.031,.027),BRASS,Y*angle)
		for step:int in range(-5 if rear else -3,6 if rear else 4):
			var offset:=step*1.287
			if abs(step) in [2,3] and rear: continue
			if step==1 and not rear: continue
			var at:=p+side*offset+inward*.188
			_m.box(at+Y*1.512,Vector3(.107,3.041,.218),CEDAR,Y*angle)
			_m.box(at+Y*2.653,Vector3(.297,.231,.263),PINE,Y*angle)
			_m.box(at+Y*2.57,Vector3(.334,.044,.292),SUN,Y*angle)
	for p:Vector3 in _apertures():
		_window(p)
	for side:int in [-1,1]:
		_shelf(Vector3(5.14*side,.714,-4.533),X,Z,0.0,side>0)
		_fern(Vector3(6.355*side,.11,-4.473),.80)
		_fern(Vector3(6.48*side,.11,4.46),.49)
	_shelf(Vector3(-6.596,.714,-1.846),Z,X,PI*.5,false)
	_fern(Vector3(-6.546,.105,3.714),.77)
	# Turquoise rune plaques distinguish the dispensary from the inn.
	for i:int in [-1,1]:
		var p:=Vector3(i*.671,1.769,-4.559)
		_m.box(p,Vector3(.817,1.48,.081),AZURE)
		for sign_x:float in [-1.,1.]:
			_m.box(p+X*sign_x*.36+Z*.049,Vector3(.027,1.48,.024),BRASS)
		for j:int in 4:
			var h:=p+Y*(.36-j*.187)
			var phase:=j*1.81
			_m.rod(h+Z*.057+X*.171*cos(phase),h-Y*.187+Z*.057+X*.171*cos(phase+1.81),.016,.017,SUN)
			_light.oval(h+X*.171*cos(phase)+Z*.078,Vector3.ONE*.041,"7af8d8",6,3)
	for i:int in [-1,0,1]:
		var p:=Vector3(i*1.728,2.43,-4.325)
		_m.rod(p+Y*.6,p+Y*.19,.014,.014,BRASS)
		_lantern(p,1.2)

func _window(p:Vector3) -> void:
	var side:=X if p.x> -6.0 else Z
	var inward:=Z if p.x> -6.0 else X
	var angle:=0.0 if p.x> -6.0 else PI/2
	# Six mullion bays with a round leaded fanlight.
	_m.box(p-Y*.46,Vector3(1.642,1.463,.152),CEDAR,Y*angle)
	_light.box(p-Y*.411+inward*.092,Vector3(1.459,1.233,.032),"ffcf77",Y*angle)
	for i:int in range(-2,3):
		_m.box(p+side*i*.246-Y*.459+inward*.128,Vector3(.032,1.206,.041),AZURE,Y*angle)
	for j:int in 4:
		var y:=j*.349-1.029
		_m.box(p+Y*y+inward*.133,Vector3(1.54,.035,.044),DARK,Y*angle)
		for i:int in [-1,1]:
			_light.box(p+Y*(y+.156)+side*.616*i+inward*.119,Vector3(.215,.301,.04),"80dddf",Y*angle)
	for i:int in 16:
		var a:=PI*i/16
		var b:=PI*(i+1)/16
		var d:=side*cos(a)+Y*sin(a)
		var e:=side*cos(b)+Y*sin(b)
		var origin:=p+inward*.15
		_light.tri(origin,origin+d*.76,origin+e*.76,Color("ffc86a" if i in [1,2,7,8,13,14] else "67e3df"))
		_m.rod(origin+d*.781,origin+e*.781,.085,.085,CEDAR,6)
		if i%2==0:_m.rod(origin+d*.18+inward*.035,origin+d*.733+inward*.035,.015,.021,BRASS,5)
	_m.rod(p+inward*.146,p+inward*.201,.224,.203,AZURE,14)
	_light.box(p+inward*.214,Vector3(.153,.153,.028),"ffe4a1",Vector3(0,angle,.785))
	_m.box(p-Y*1.155+inward*.103,Vector3(1.893,.121,.398),PINE,Y*angle)
	_m.box(p-Y*1.098+inward*.299,Vector3(1.899,.024,.036),BRASS,Y*angle)

func _shelf(p:Vector3,u:Vector3,v:Vector3,a:float,books:bool) -> void:
	_m.box(p+Y*.871-v*.046,Vector3(1.944,1.829,.115),WALNUT,Y*a)
	for j:int in 4:
		var center:=p+Y*j*.506+v*.087
		_m.box(center,Vector3(2.008,.092,.412),PINE,Y*a)
		_m.box(center+v*.209,Vector3(2.017,.021,.018),SUN,Y*a)
		if j==3:break
		if books and j!=1:
			for i:int in 12:
				var h:=_rng.randf_range(.243,.383)
				var b:=center+u*(i-5.5)*.141+Y*(h*.5+.046)
				_m.box(b,Vector3(.117,h,.23),[TEAL,PLUM,"755035",AZURE][(j+i)%4],Y*a)
				_m.box(b+v*.119+Y*.053,Vector3(.109,.026,.021),BRASS,Y*a)
		else:
			for i:int in 6:
				_vial(center+u*(i-2.5)*.267+Y*.043,[JADE,PLUM,"769845","dda247"][i%4],_rng.randf_range(.78,1.15))
	for k:int in [-1,1]:
		_m.box(p+u*k*.906+Y*.855+v*.119,Vector3(.096,1.775,.327),CEDAR,Y*a)
		_m.box(p+u*k*.906+Y*1.668+v*.129,Vector3(.17,.085,.373),BRASS,Y*a)
		_fern(p+Y*1.56+u*k*.427+v*.097,.48)

func _fern(p: Vector3,scale_f: float) -> void:
	_m.rod(p,p+Y*.38*scale_f,.146*scale_f,.246*scale_f,PLUM,8)
	_m.rod(p+Y*.31*scale_f,p+Y*.36*scale_f,.255*scale_f,.249*scale_f,BRASS,8)
	for j:int in 13:
		var d:=(X*cos(j*2.399)+Z*sin(j*2.399))*scale_f
		var wide:=d.cross(Y)
		var foot:=p+Y*.345*scale_f
		var high:=.53+.13*(j%4)
		var bend:=foot+d*.168+Y*high*.74*scale_f
		var tip:=foot+d*(.27+.09*(j%3))+Y*(high-.233)*scale_f
		var green:=Color(LEAF if j%2 else "267963")
		_m.tri(foot,bend+wide*.077,tip,green)
		_m.tri(foot,tip,bend-wide*.069,green.lightened(.155))
		if j%4==0:
			_m.oval(bend+Y*.014,Vector3.ONE*.067*scale_f,"eda444",6,3)

func _vial(p:Vector3,tint:String,scale_f:float) -> void:
	var h:=Y*scale_f
	_m.rod(p,p+h*.217,.075*scale_f,.078*scale_f,tint,7)
	_m.rod(p+h*.214,p+h*.265,.078*scale_f,.031*scale_f,tint,7)
	_m.rod(p+h*.267,p+h*.355,.039*scale_f,.037*scale_f,BRASS,7)
	_m.rod(p+h*.074,p+h*.127,.08*scale_f,.081*scale_f,PEARL,7)

func _lantern(p:Vector3,k:float) -> void:
	var h:=Y*k
	_light.oval(p,Vector3(.107,.174,.107)*k,"ffce79",8,4)
	for side:int in [-1,1]:
		_m.rod(p+h*.135*side,p+h*.201*side,.162*k,.063*k,BRASS,8)
		_m.rod(p-h*.151+X*.097*k*side,p+h*.151+X*.097*k*side,.011*k,.011*k,WALNUT,5)

func _furniture(p: Vector3,w:float,h:float,d:float) -> void:
	for i:int in [-1,1]:
		for j:int in [-1,1]:
			var foot:=p+X*i*(.5*w-.089)+Z*j*(.5*d-.094)
			_m.rod(foot,foot+Y*(h-.098),.048,.076,CEDAR,7)
			_m.rod(foot+Y*.046,foot+Y*.123,.064,.067,BRASS,7)
	_m.box(p+Y*(h-.149),Vector3(w-.02,.192,d-.024),WALNUT)
	_m.box(p+Y*(h-.075),Vector3(w+.012,.021,d+.012),BRASS)
	_m.box(p+Y*(h-.031),Vector3(w,.062,d),PINE)
	for i:int in [-1,1]:
		var drawer:=p+Y*(h-.163)+Z*(d*.5)+X*i*w*.222
		_m.box(drawer,Vector3(w*.419,.139,.044),CEDAR)
		_m.oval(drawer+Z*.044,Vector3(.071,.032,.038),SUN,6,3)

func _bed() -> void:
	var p:=BEDSIDE
	_furniture(p,.98,.503,1.326)
	_m.box(p+Y*.573,Vector3(.91,.148,1.319),PEARL)
	_m.box(p+Y*.683+Z*.169,Vector3(.936,.109,.965),"7fc3af")
	_m.oval(p+Y*.706-Z*.462,Vector3(.394,.116,.19),"ffe7c5",12,6,Vector3(.25,0,0))
	_m.box(p+Y*.74+Z*.419,Vector3(.958,.05,.312),TEAL)
	for j:int in [-1,1]:
		_m.box(p+Y*.767+Z*(.419+.12*j),Vector3(.951,.013,.023),SUN)
		_m.box(p+Y*.528+Z*.421+X*j*.482,Vector3(.023,.477,.312),TEAL)
		_m.box(p+Y*.305+Z*.421+X*j*.484,Vector3(.032,.029,.316),SUN)
		for i:int in [-1,1]:
			var at:=p+X*j*.444+Z*i*.628
			var h:=1.12 if i<0 else .769
			_m.rod(at+Y*.4,at+Y*h,.052,.047,CEDAR)
			_m.oval(at+Y*h,Vector3.ONE*.064,BRASS,8,4)
	_m.box(p+Y*.87-Z*.63,Vector3(.898,.308,.079),PINE)
	for i:int in range(-2,3):
		_m.box(p+Vector3(.162*i,.777,.419),Vector3(.073,.012,.073),PEARL,Y*(PI/4))
	var stand:=p-X*.531-Z*.53
	_m.rod(stand+Y*.117,stand+Y*1.981,.028,.02,BRASS)
	_m.rod(stand+Y*1.947,stand+Y*1.947+X*.293,.023,.023,SUN)
	_lantern(stand+Y*1.725+X*.242,1.1)
	# Gathered linen screen. Its pole is behind the pillow, never across the foot.
	for i:int in 8:
		var h:=stand+X*(.047+.129*i)+Z*.012*cos(i*PI)
		var peak:=h+Y*1.938
		var foot:=h+Y*1.016
		var tie:=h.lerp(stand,0.67)+Y*1.363
		_m.quad(peak-X*.072,peak+X*.072,tie+X*.033,tie-X*.033,Color("e4dabb" if i%2 else "fff0cc"))
		_m.quad(tie-X*.033,tie+X*.033,foot+X*.072,foot-X*.072,Color("abd7c8" if i%2 else "9bbfb1"))
	_m.rod(stand+Y*1.936,stand+Y*1.936+X*1.099,.017,.024,BRASS,7)
	_m.box(stand+Vector3(.166,1.355,.023),Vector3(.384,.068,.054),TEAL)

func _counter() -> void:
	var p:=DESK+Z*.22
	_furniture(p,1.32,.84,.58)
	_m.box(p+Vector3(0,.431,.255),Vector3(1.122,.39,.048),TEAL)
	_m.box(p+Vector3(0,.457,.302),Vector3(.192,.192,.032),BRASS,Z*(PI/4))
	_light.box(p+Vector3(0,.457,.329),Vector3(.106,.106,.017),"93f1d7",Z*(PI/4))
	for i:int in [-1,1]:
		_m.box(p+Vector3(.445*i,.436,.297),Vector3(.028,.319,.013),SUN)
		_m.box(p+Vector3(.398*i,.436,.296),Vector3(.019,.317,.012),BRASS)
	for i:int in 3:
		_m.box(p+Vector3(-.428,.86+.019*i,.063),Vector3(.258,.016,.299),PEARL if i else AZURE,Y*(.064*i))
	for j:int in 5:
		_m.box(p+Vector3(-.422,.909,.036*j-.013),Vector3(.139+.015*(j%2),.007,.013),CEDAR,Y*.128)
	_vial(p+Vector3(.497,.842,-.136),PLUM,.85)
	_vial(p+Vector3(.537,.842,.071),JADE,.71)

func _laboratory() -> void:
	_furniture(LAB,1.25,.851,.882)
	_m.box(LAB+Y*.864,Vector3(1.091,.027,.714),AZURE)
	var still:=LAB+Vector3(-.236,.874,0)
	for i:int in [-1,1]:
		_m.rod(still+X*i*.188,still+X*i*.112+Y*.339,.031,.024,BRASS,7)
	_light.oval(still+Y*.117,Vector3(.137,.113,.137),"ff8b38",8,5)
	_m.rod(still+Y*.214,still+Y*.266,.245,.245,CEDAR,12)
	_m.oval(still+Y*.466,Vector3(.223,.252,.216),JADE,12,6)
	_light.oval(still+Y*.439,Vector3(.225,.144,.219),"28b296",12,5)
	_m.ring(still+Y*.524,Vector2(.225,.219),.018,SUN,X*PI/2)
	_m.rod(still+Y*.617,still+Y*.832,.121,.047,BRASS,10)
	_m.rod(still+Y*.811,still+Y*.863,.073,.076,SUN,8)
	var points: Array = [still+Y*.842,still+Y*.949,still+Y*1.014+X*.073]
	var radii: Array = [.046,.039,.036]
	for i:int in 37:
		var a:=i*TAU/12.0
		points.append(LAB+Vector3(.269+.127*cos(a),1.86-i*.0121,.125*sin(a)))
		radii.append(.021)
	points.append(LAB+Vector3(.342,1.375,.168))
	points.append(LAB+Vector3(.342,1.308,.168))
	radii.append_array([.024,.026])
	_m.tube(points,radii,Color(BRASS),8)
	var beaker:=LAB+Vector3(.342,.881,.168)
	_m.rod(beaker,beaker+Y*.166,.091,.116,PEARL,9)
	_m.rod(beaker+Y*.164,beaker+Y*.175,.113,.114,TEAL,9)
	_light.rod(beaker+Y*.176,beaker+Y*.183,.103,.105,"72ebd2",9)
	for i:int in 3:_vial(LAB+Vector3(.047+i*.199,.875,-.239),[JADE,PLUM,"cc8d31"][i],.82)

var _nurse_head: MeshInstance3D
var _nurse_lids: MeshInstance3D
var _nurse_upper: MeshInstance3D
var _nurse_fore: MeshInstance3D
var _nurse_hand: MeshInstance3D
const NURSE_AT := Vector3(0,0,-3.27)
const NURSE_BOWL := Vector3(.071,.84,-2.794)
const NURSE_SKIN := "995133"
const NURSE_SHOULDER := Vector3(.246,1.185,.022)
const NURSE_GRIP := .224

func _assemble_nurse() -> void:
	if not _parts.has("HealerApron"):
		for k:int in [-1,1]:
			_m.oval(Vector3(k*.117,.092,.048),Vector3(.096,.091,.161),"4a2c2d")
			_m.rod(Vector3(k*.117,.09,0),Vector3(k*.117,.36,0),.079,.084,"683b2a")
		_m.loft([[.193,.325,.27,0.,-.043],[.221,.333,.275,0.,-.044],[.644,.24,.216,0.,0.],[.898,.186,.143,0.,0.],[1.133,.24,.184,0.,.013],[1.239,.188,.14,0.,.012]],Color("13625f"))
		_m.loft([[.224,.332,.277,0.,-.041],[.257,.326,.274,0.,-.041]],Color("d9af64"))
		_m.loft([[.51,.264,.246,0.,.011],[.571,.261,.242,0.,.011],[.907,.195,.158,0.,.011],[1.149,.218,.191,0.,.025]],Color("f7e9c7"))
		_m.loft([[.844,.228,.184,0.,.019],[.925,.215,.181,0.,.019]],Color("784832"))
		_m.box(Vector3(0,.89,.205),Vector3(.094,.065,.022),"efae57")
		_m.rod(Y*1.214,Y*1.427,.096,.091,NURSE_SKIN)
		_m.oval(Vector3(0,1.196,.014),Vector3(.298,.095,.218),"25837a",10,5)
		for k:int in [-1,1]:
			_m.rod(Vector3(k*.175,1.233,.157),Vector3(0,1.102,.215),.028,.034,"fff1ce")
			_m.oval(Vector3(.23*k,1.17,.028),Vector3(.103,.108,.123),"f4e0ae")
		_m.box(Vector3(0,1.104,.236),Vector3(.079,.079,.026),"efc061",Vector3(0,0,.785))
		_m.oval(Vector3(0,1.104,.253),Vector3(.025,.038,.012),"14ae9f",6,4)
		# Brace the stone bowl while grinding leaves with the opposite hand.
		var elbow:=Vector3(-.322,.927,.126)
		var wrist:=NURSE_BOWL-NURSE_AT+Vector3(-.228,.111,-.038)
		_m.rod(Vector3(-.239,1.181,.022),elbow,.096,.086,"f4e0ae",9)
		_m.rod(elbow,wrist,.076,.047,NURSE_SKIN)
		_m.rod(elbow,elbow.lerp(wrist,.35),.092,.085,"25837a")
		_m.rod(elbow.lerp(wrist,.71),elbow.lerp(wrist,.83),.063,.062,"efb658")
		_m.oval(wrist+Vector3(.045,.002,.035),Vector3(.065,.046,.065),NURSE_SKIN)
		for j:int in 4:
			_m.oval(wrist+Vector3(.064,.038-j*.02,.078),Vector3(.038,.013,.023),"b26544",5,3)
	_part(self,"HealerApron",NURSE_AT)
	if not _parts.has("HealerFace"):
		_m.oval(Vector3(0,.064,-.025),Vector3(.244,.265,.243),"271926",12,7)
		_m.oval(Vector3(0,.038,.043),Vector3(.203,.23,.193),NURSE_SKIN,12,7)
		_m.oval(Vector3(0,-.059,.238),Vector3(.031,.036,.031),"b66a49",7,4)
		_m.oval(Vector3(0,-.101,.202),Vector3(.048,.012,.014),"722f34",7,4)
		for k:int in [-1,1]:
			_m.oval(Vector3(k*.205,.002,.038),Vector3(.041,.065,.043),NURSE_SKIN)
			_m.ring(Vector3(k*.218,-.064,.071),Vector2(.029,.049),.009,"f5b95b")
			var eye:=Vector3(k*.079,-.007,.219)
			_m.oval(eye,Vector3(.042,.018,.01),"f6deb7",8,4)
			_m.oval(eye+Z*.009,Vector3(.019,.024,.012),"241920",7,4)
			_m.oval(eye+Z*.021+Y*.008,Vector3.ONE*.005,"fff7da",5,3)
			_m.rod(eye+Vector3(-k*.04,.051,.002),eye+Vector3(k*.053,.062,-.039),.012,.009,"382328")
		# Burnished circlet between the dark crown coils and piled braids.
		for j:int in 12:
			var a:=TAU*j/12.0
			_m.oval(Vector3(.171*cos(a),.186+.024*sin(a),.172*sin(a)-.018),Vector3(.081,.102,.091),"36212b" if j%2 else "291826",7,4)
		_m.oval(Vector3(0,.281,-.056),Vector3(.201,.074,.195),"29877a",10,4)
		_m.ring(Vector3(0,.307,-.056),Vector2(.196,.194),.012,"efbf69",X*PI*.5)
		for j:int in 8:
			var a:=TAU*j/8.0
			_m.oval(Vector3(.11*cos(a),.382,.105*sin(a)-.071),Vector3(.084,.109,.091),"35212c" if j%2 else "281724",7,4)
		_m.oval(Vector3(0,.429,-.072),Vector3(.095,.085,.102),"3b2532")
		_m.rod(Vector3(-.23,.31,-.051),Vector3(.223,.451,-.051),.011,.017,"dda752")
		_m.oval(Vector3(.224,.451,-.051),Vector3.ONE*.033,"55decd",6,4)
	_nurse_head=_part(self,"HealerFace",NURSE_AT+Y*1.476)
	if not _parts.has("HealerBlink"):
		for k:int in [-1,1]:
			_m.oval(Vector3(k*.079,-.007,.224),Vector3(.055,.034,.023),NURSE_SKIN,7,4)
			_m.rod(Vector3(k*.039,-.011,.242),Vector3(k*.124,-.008,.238),.006,.005,"251725")
	_nurse_lids=_part(_nurse_head,"HealerBlink",Vector3.ZERO)
	if not _parts.has("HerbMortar"):
		_m.loft([[.002,.092,.092,0.,0.],[.024,.117,.117,0.,0.],[.056,.103,.103,0.,0.],[.149,.184,.184,0.,0.],[.174,.174,.174,0.,0.]],Color("375062"),13)
		_m.rod(Y*.137,Y*.16,.187,.187,"e9b860",13)
		_m.rod(Y*.174,Y*.177,.151,.151,"48763d",12)
		for j:int in 8:
			var a:=TAU*j/8.0
			_m.oval(Vector3(.108*cos(a),.181,.108*sin(a)),Vector3(.033,.017,.035),"9ec64c" if j%2 else "53b879",6,3)
	_part(self,"HerbMortar",NURSE_BOWL)
	if not _parts.has("HealerUpper"):
		_m.rod(Vector3.ZERO,Y*.304,.099,.081,"f5e5be",9)
		_m.oval(Y*.288,Vector3(.089,.08,.09),"278072")
	_nurse_upper=_part(self,"HealerUpper",NURSE_AT+NURSE_SHOULDER)
	if not _parts.has("HealerFore"):
		_m.rod(Vector3.ZERO,Y*.316,.08,.048,NURSE_SKIN)
		_m.rod(Vector3.ZERO,Y*.089,.092,.083,"278072")
		_m.rod(Y*.224,Y*.25,.061,.059,"efb758")
	_nurse_fore=_part(self,"HealerFore",Vector3.ZERO)
	if not _parts.has("HealerPress"):
		_m.rod(Vector3.ZERO,Y*.359,.047,.031,"785338",9)
		_m.oval(Y*.017,Vector3(.064,.064,.064),"779092")
		_m.rod(Y*.322,Y*.352,.04,.042,"ffca69",8)
		_m.oval(Y*NURSE_GRIP+X*.027,Vector3(.061,.066,.05),NURSE_SKIN)
		for j:int in 4:
			_m.oval(Vector3(-.007,NURSE_GRIP+.041-j*.025,.038),Vector3(.045,.015,.021),"af6344",5,3)
		_m.oval(Vector3(-.042,NURSE_GRIP+.011,.008),Vector3(.022,.044,.027),"c47551",6,4)
	_nurse_hand=_part(self,"HealerPress",Vector3.ZERO)

func _nurse_pose(s: State,t: float,reduced: bool) -> void:
	var time:=0.0 if reduced else t
	var d:=s.pos-Vector2(NURSE_AT.x,NURSE_AT.z)
	var attention:=1.0-smoothstep(1.25,2.6,d.length())
	var turn:=clampf(atan2(d.x,d.y),-1.15,1.15)
	_nurse_head.rotation=Vector3(.36-.39*attention+.038*sin(time*2.1),.14+attention*(turn-.14),.031*sin(time*1.89))
	_nurse_lids.visible=not reduced and fmod(time,4.31)>.4+3.78
	var a:=time*4.62
	var orbit:=Vector3(cos(a),0,sin(a))
	var lift:=.022*(1.0+sin(2.0*a))
	_nurse_hand.position=NURSE_BOWL+Y*(.153+lift)+orbit*.065
	_nurse_hand.rotation=Vector3(.084*sin(a),0,-.25-.11*cos(a))
	# Solve both sleeve lengths against the pestle, keeping the hand closed.
	var wrist:=_nurse_hand.transform*(Y*NURSE_GRIP+X*.054)
	var root_pos:=_nurse_upper.position
	var axis:=(wrist-root_pos).normalized()
	var distance:=wrist.distance_to(root_pos)
	var along:=(distance*distance+.304*.304-.316*.316)/(2.0*distance)
	var offset:=sqrt(maxf(0.0,.304*.304-along*along))
	var elbow:=root_pos+axis*along+(X-Y).slide(axis).normalized()*offset
	_nurse_upper.quaternion=Quaternion(Y,(elbow-root_pos).normalized())
	_nurse_fore.position=elbow
	_nurse_fore.quaternion=Quaternion(Y,(wrist-elbow).normalized())
