extends Node3D
## Rainmarket, between the municipal bus loop and the canal towpath.
## Only the bus and the water move. Meshes are shared between visits.
const State = preload("res://core/state.gd")
const Terrain = preload("res://pilgrimage3d/terrain.gd")
const SurfaceKit = preload("res://pilgrimage3d/arena_grounds_batch.gd")
const BAKERY := Vector3(-4,0,-2)
const STOP := Vector3(0,0,-3)
const RADIO := Vector3(4,0,-2)
const EXIT := Vector3(0,0,4)
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const SHADE := Color("172133")
const ZINC := Color("5b7481")
const STEEL := Color("a7bcc2")
const BRONZE := Color("bf7947")
const WOOD := Color("995239")
const CREAM := Color("efddb8")
const SAFFRON := Color("ffc266")
const TEAL := Color("2c7579")
const WHITE := Color("fcf0da")
const AQUA := Color("66e5ff")
const JADE := Color("88ffd0")
const PINK := Color("ff5b54")
const GLOW := Color("ffab47")

class Kit extends SurfaceKit:
	static var mist: StandardMaterial3D

	func pane(p:Vector3,u:Vector3,v:Vector3,tint:Color) -> void:
		lit.quad(p-u-v,p+u-v,p+u+v,p-u+v,tint)

	func halo(p:Vector3,u:Vector3,v:Vector3,tint:Color,weight:float) -> void:
		var base := fire._verts.size()
		var n := u.cross(v).normalized()
		fire._v(p,n,Color(tint,weight))
		for j in 16:
			var a := j*TAU/16
			fire._v(p+u*cos(a)+v*sin(a),n,Color(tint,0.0))
			fire._face(base,base+1+j,base+1+(j+1)%16)

	func bake_street() -> Array[ArrayMesh]:
		var layers := bake(true)
		if layers[2].get_surface_count():
			if not mist:
				mist = StandardMaterial3D.new()
				mist.vertex_color_use_as_albedo = true
				mist.vertex_color_is_srgb = true
				mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mist.cull_mode = BaseMaterial3D.CULL_DISABLED
				mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mist.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			layers[2].surface_set_material(0,mist)
		return layers

static var _cache: Dictionary = {}
var _wet := ShaderMaterial.new()
var _borough := preload("res://pilgrimage3d/district_horizon.gd").new(true)
var _lamps: Array[OmniLight3D] = []
var _sign: Node3D
var bus := preload("res://pilgrimage3d/rainmarket_bus.gd").new()

func _init() -> void:
	_wet.shader = preload("res://pilgrimage3d/rainmarket.gdshader")
	_wet.set_shader_parameter("fleck",Terrain._material(true).get_shader_parameter("fleck"))
	var river:=_place("FarBank",_river,false)
	river.get_node("Lights").material_override=_borough.paint
	var road := _place("Paving",_road,false)
	road.get_child(0).material_override = _wet
	_place("Waterfront",_waterfront)
	_place("Bakery",_store.bind(false)).position = BAKERY
	_place("Workshop",_store.bind(true)).position = RADIO
	_place("BusStop",_shelter).position = STOP
	_sign = _place("Restored",_restored,false)
	_sign.position = STOP
	_sign.hide()
	if not _cache.has("Apartments"):
		var flats := preload("res://pilgrimage3d/rainmarket_flats.gd").new()
		flats.build()
		_cache["Apartments"] = flats.bake(true)
	_borough.sightline(_place("Apartments",Callable(),false))
	bus.name = "Bus"
	add_child(bus)
	bus.drive(0.0)
	for i in 3:
		var light := OmniLight3D.new()
		var station: Vector3 = [BAKERY,RADIO,STOP][i]
		light.position = station+Vector3(0,1.97,-1.16 if i==2 else -1.78)
		light.light_color = [GLOW,AQUA,JADE][i]
		light.omni_range = 4.16
		light.omni_attenuation = 1.32
		light.visible = i!=2
		_lamps.append(light)
		add_child(light)

func _place(key:String,draw:Callable,shadows:=true) -> Node3D:
	if not _cache.has(key):
		var k := Kit.new()
		draw.call(k)
		_cache[key] = k.bake_street()
	var host := Node3D.new()
	host.name = key
	add_child(host)
	var layers: Array[ArrayMesh] = _cache[key]
	for i in layers.size():
		if not layers[i].get_surface_count(): continue
		var mesh := MeshInstance3D.new()
		mesh.mesh = layers[i]
		mesh.name = ["Structure","Lights","Halos"][i]
		if i>0 or not shadows:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.add_child(mesh)
	return host

static func boarding(s:State,reduced:bool) -> bool:
	return reduced or absf(fposmod(s.elapsed+9.0,18.0)-9.0)<=2.5

func sync(s:State,reduced:bool) -> void:
	var t := 0.0 if reduced else s.elapsed
	var power: bool = s.flags.get("market_lights",false)==true
	var evening := 1.0-smoothstep(-0.18,0.48,sin((s.minute+s.clock-360.0)*PI/720.0))
	_borough.update(t,evening,s.pos)
	bus.drive(t)
	_wet.set_shader_parameter("elapsed",t)
	_wet.set_shader_parameter("power",1.0 if power else 0.0)
	_wet.set_shader_parameter("evening",evening)
	_sign.visible = power
	_lamps[2].visible = power
	for lamp in _lamps:
		lamp.light_energy = lerpf(0.76,1.84,evening)

func _river(k:Kit) -> void:
	_borough.build(k.lit)

func _road(k:Kit) -> void:
	k.panel(0,0,58,52,-.84,TEAL)
	k.panel(0,-6.99,50,2.74,-.052,SHADE)
	k.panel(0,-8.81,50,.91,-.006,ZINC)
	k.panel(0,-3.135,14.2,4.97,-.006,Color("9b9291"))
	k.panel(0,.70,14.2,2.70,-.041,Color("425063"))
	k.panel(0,3.40,14.2,2.70,-.006,Color("879298"))
	for z:float in [-.5,1.9]:
		k.panel(0,z,14.2,.145,-.037,SHADE)
		for x in range(-6,7):
			k.panel(x,z,.978,.106,-.034,ZINC)
		for x in [-5,-2,2,5]:
			k.panel(x,z,.58,.192,-.031,SHADE)
			for j in 9: k.panel(x+(j-4)*.065,z,.025,.153,-.027,STEEL)
	for j in 6:
		k.panel(0,-.266+j*.388,1.79,.217,-.035,Color("d7d9c9"))
	for side:int in [-1,1]:
		k.panel(side*1.243,.7,.106,2.16,-.032,CREAM)
		for z:float in [-.271,1.671]:
			k.panel(side*4.48,z,5.26,.061,-.034,SAFFRON)
		for j in 3: k.panel(side*(2.20+1.91*j),.7,.94,.073,-.034,CREAM)
		for j in 2:
			var p := Vector3(side*.183,.003,3.79+j*.278)
			var v := (Z-X*side)*.184
			var u := (Z+X*side)*.037
			k.quad(p-u-v,p+u-v,p+u+v,p-u+v,SAFFRON)
	k.panel(0,-5.49,13.9,.111,-.003,SAFFRON)
	for z:float in [-.86,2.26]:
		k.panel(0,z,2,.254,-.002,Color("bd823a"))
		for i in 19:
			for j in 2: k.panel((i-9)*.104,z+.058-j*.116,.047,.047,.002,SAFFRON)

func _waterfront(k:Kit) -> void:
	k.box(Vector3(0,-.563,-.429),Vector3(14.2,.99,10.42),SHADE)
	k.box(Vector3(0,-.568,-7.56),Vector3(48,.99,4.03),SHADE)
	for z:float in [-.668,2.068]:
		for i in range(-8,9):
			k.box(Vector3(i*.831,-.057,z),Vector3(.82,.104,.117),STEEL)
	# Cast iron utility lids with drainage slots and a bronze tide mark.
	for pos:Vector3 in [Vector3(-3.5,-.033,.25),Vector3(4.22,-.033,1.22)]:
		k.tube(pos-Y*.023,pos,.345,.345,SHADE,24)
		k.tube(pos,pos+Y*.003,.298,.298,ZINC,24)
		for i in range(-3,4):
			k.panel(pos.x,pos.z+i*.067,.474-.019*i*i,.032,-.026,SHADE)
		k.ring(pos+Y*.011,.256,.015,BRONZE)
	for side:int in [-1,1]:
		# Open rail returns either side of the south footbridge.
		for i in 6:
			var p := Vector3(side*(1.193+1.072*i),0,4.72)
			k.box(p-Y*.18,Vector3(1.06,.411,.271),ZINC)
			_bollard(k,p,i%3==0)
			if i<5:
				for h:float in [.145,.316]:
					k.beam(p+Y*h,p+Y*h+X*1.072*side,.019 if h<.2 else .033,SHADE)
		for i in 10:
			var p := Vector3(side*6.92,0,4.65-i*1.061)
			k.box(p-Y*.223,Vector3(.264,.416,1.053),ZINC)
			if side<0 or i in [3,4]: continue
			_bollard(k,p,i%3==0)
			if i<9 and i!=2: k.beam(p+Y*.292,p+Y*.292-Z*1.06,.031,SHADE)
		for i in 3:
			_planter(k,Vector3((2.25+2.031*i)*side,0,4.677),X,i+side)
		for z:float in [-2.94,2.95]:
			_planter(k,Vector3(6.82,0,z),Z,3)
			_planter(k,Vector3(-6.68,0,z),Z,5)
			_lamp(k,Vector3(-6.689,0,z))
		k.box(Vector3(side*1.023,-.183,10.55),Vector3(.143,.445,12.1),ZINC)
		k.glow(Vector3(side*1.023,.05,10.55),Vector3(.064,.024,12.1),SAFFRON)
		for i in 10:
			var p := Vector3(side*1.03,0,4.862+1.162*i)
			_bollard(k,p,true)
			k.box(p+Y*.366+Z*.581,Vector3(.07,.075,1.17),SHADE)
	for j in 39:
		var wood := WOOD.lerp(BRONZE,.37+.21*sin(j*91.42))
		k.box(Vector3(0,-.087,4.894+j*.31),Vector3(2.01,.15,.297),wood)
	_skiff(k,Vector3(-3.91,-.84,5.985))
	_alder(k,Vector3(-6.698,0,3.61))
	# Low opposing quay. Leave the eastern view open over the canal.
	k.box(Vector3(12.85,-.634,-.485),Vector3(3.47,1.07,10.457),SHADE)
	for j in 13:
		var bank := Vector3(11.42,-.048,j*.8-5.244)
		k.box(bank,Vector3(.675,.145,.78),ZINC)
		k.box(bank+X*1.806,Vector3(2.9,.111,.793),Color("887d77"))
		if j%3==0 and j!=9:
			_bollard(k,bank,true)
		if j%3==2 and j!=8:
			_planter(k,bank+X*.133,Z,j)
	for j in 4:
		_alder(k,Vector3(12.553,-.051,[-4.48,-1.76,2.55,4.13][j]))
	# Stained leaves gather along the gutters after the rain.
	var rng := RandomNumberGenerator.new()
	rng.seed = 19288
	for i in 107:
		var a := Vector3(rng.randf_range(-6.65,6.65),.007,[-.79,2.19,4.47][i%3]+rng.randf_range(-.13,.13))
		if absf(a.x)<1.10: continue
		var u := X.rotated(Y,rng.randf()*TAU)*rng.randf_range(.038,.086)
		var v := u.cross(Y)*.408
		var shade:Color = [BRONZE,WOOD,CREAM,Color("b56536")][i%4]
		k.quad(a-u,a+v,a+u,a-v,shade)

func _bollard(k:Kit,p:Vector3,on:bool) -> void:
	k.tube(p-Y*.45,p+Y*.37,.076,.062,SHADE,7)
	k.tube(p+Y*.38,p+Y*.425,.084,.069,BRONZE,7)
	if on:
		k.glow(p+Y*.348,Vector3(.129,.111,.129),SAFFRON)
		k.halo(p+Y*.39,X*.396,Z*.396,GLOW,.36)

func _lamp(k:Kit,p:Vector3) -> void:
	k.tube(p,p+Y*3.15,.087,.046,SHADE,8)
	k.tube(p,p+Y*.347,.148,.093,ZINC,8)
	k.beam(p+Y*2.77,p+Y*3.165+X*.41,.047,SHADE)
	p += Y*3.16+X*.38
	k.box(p,Vector3(.92,.123,.339),SHADE)
	k.glow(p-Y*.073,Vector3(.84,.044,.288),WHITE)
	k.halo(p-Y*.11,(X-Z)*.76,Y*.79,SAFFRON,.432)
	k.halo(p-Y*3.141,X*1.71,Z*2.15,GLOW,.294)

func _planter(k:Kit,p:Vector3,axis:Vector3,seed_value:int) -> void:
	var v := axis.cross(Y).abs()
	k.box(p+Y*.147,axis*1.13+v*.376+Y*.326,Color("586267"))
	k.box(p+Y*.295,axis*1.18+v*.421+Y*.094,Color("9b9589"))
	k.box(p+Y*.348,axis*1.083+v*.348+Y*.019,SHADE)
	for j in 34:
		var phase := j*2.399963+seed_value
		var c := p+Y*.344+axis*sin(phase*6.0)*.492
		var ray := Vector3(cos(phase),0,sin(phase))*(.155+.075*cos(j))
		var tip := c+ray+Y*(.148+.098*sin(j*13.519))
		var mid := c+ray*.34+Y*.181
		var w := ray.normalized().cross(Y)*(.027+.031*absf(cos(j)))
		var green:Color = [Color("648d52"),Color("447661"),Color("1e5c52"),Color("9da95c")][j%4]
		k.quad(c,mid+w,tip,mid-w,green)
		if j%6==0:
			k.pot(mid+Y*.019,Vector3(.054,.044,.055),PINK if j%4 else CREAM,5)

func _shelter(k:Kit) -> void:
	var back := Vector3(0,0,-2.47)
	for side:int in [-1,1]:
		var p := back+X*1.49*side
		k.box(p+Y*1.14,Vector3(.089,2.28,.105),SHADE)
		k.box(p+Y*2.247+Z*.64,Vector3(.086,.131,1.47),ZINC)
		k.beam(p+Y*1.815,p+Y*2.22+Z*.58,.044,SHADE)
		k.box(p+Y*1.21+Z*.19,Vector3(.065,1.92,.126),STEEL)
	# Slender roof ribs around translucent strips of blue safety glass.
	for i in 7:
		var q := back+Y*2.308+X*(i-3)*.496+Z*.624
		k.box(q,Vector3(.047,.081,1.50),SHADE)
		if i<6:
			var a := q+X*.023
			var b := q+X*.473
			k.fire.quad(a-Z*.708,a+Z*.708,b+Z*.708,b-Z*.708,Color("659dc632"))
			if i in [0,1,5]:
				k.fire.quad(a-Z*.619,a-Z*.396,b+Z*.425,b+Z*.208,Color("b1e9fa3b"))
	k.box(back+Y*2.324,Vector3(3.12,.116,.173),ZINC)
	k.box(back+Y*2.297+Z*1.342,Vector3(3.28,.243,.168),SHADE)
	k.box(back+Y*2.287+Z*1.439,Vector3(3.12,.133,.043),TEAL)
	# Low bench, timetable, fare reader. Leave a clear 1.34 m boarding slot.
	var board := back+Vector3(-1.11,1.372,.133)
	k.box(board,Vector3(.746,.915,.09),SHADE)
	k.box(board+Z*.05,Vector3(.666,.823,.044),CREAM)
	for i in 5:
		k.box(board+Vector3(-.06,.312-.152*i,.075),Vector3(.424,.039,.014),TEAL)
		k.box(board+Vector3(.236,.312-.152*i,.075),Vector3(.066,.074,.014),WOOD)
	for i in 3:
		k.box(back+Vector3(-1.11,.439,.54+i*.126),Vector3(.83,.081,.111),BRONZE)
	for side:int in [-1,1]:
		k.box(back+Vector3(-1.11+side*.281,.204,.666),Vector3(.054,.412,.293),SHADE)
	var stem := Vector3(1.353,0,-1.508)
	k.tube(stem,stem+Y*2.587,.058,.049,SHADE,8)
	k.box(stem+Y*1.124,Vector3(.243,.414,.181),TEAL)
	k.box(stem+Y*1.172+Z*.099,Vector3(.153,.173,.025),SHADE)
	k.box(stem+Y*2.253,Vector3(.813,.667,.112),SHADE)
	k.box(stem+Y*2.253+Z*.056,Vector3(.755,.613,.038),SAFFRON)
	_route_number(k,stem+Y*2.253+Z*.084,SHADE)
	k.box(stem+Y*1.66,Vector3(.807,.376,.145),SHADE)

func _route_number(k:Kit,p:Vector3,tint:Color) -> void:
	for i:int in [-1,1]:
		k.pane(p+Vector3(-.154,i*.165,0),X*.128,Y*.03,tint)
		k.pane(p+Vector3(-.154+i*.098,0,0),X*.03,Y*.162,tint)
	k.pane(p+Vector3(.158,.165,0),X*.133,Y*.03,tint)
	k.pane(p+Vector3(.158,-.028,0),X*.032,Y*.171-X*.098,tint)

func _restored(k:Kit) -> void:
	var roof := Vector3(0,2.328,-1.003)
	k.glow(roof,Vector3(3.10,.066,.069),JADE)
	k.glow(roof-Y*.17-Z*.099,Vector3(2.73,.037,.086),WHITE)
	k.halo(roof+Z*.055,X*2.43,Y*.748,JADE,.354)
	k.halo(Vector3(0,.025,-.43),X*1.94,Z*2.06,JADE,.386)
	for i:int in [-1,1]:
		k.glow(Vector3(i*1.49,1.146,-2.366),Vector3(.042,2.091,.032),AQUA)
	var screen := Vector3(1.353,1.66,-1.426)
	k.pane(screen,X*.352,Y*.139,TEAL)
	for i in 5:
		k.pane(screen+X*(i-2)*.134+Z*.018,X*.036,Y*.073,JADE)
	k.halo(screen+Z*.05,X*.647,Y*.51,JADE,.356)
	k.glow(Vector3(1.353,1.172,-1.379),Vector3(.113,.133,.025),JADE)

func _store(k:Kit,radio:bool) -> void:
	var trim := TEAL if radio else Color("9b3834")
	var light := AQUA if radio else SAFFRON
	var p := Vector3(0,0,-2.47)
	k.box(p+Y*1.41-Z*.842,Vector3(3.974,2.82,.194),SHADE)
	k.box(p+Y*.411-Z*.21,Vector3(3.78,.822,.484),trim)
	k.box(p+Y*.842-Z*.16,Vector3(3.897,.089,.58),STEEL if radio else BRONZE)
	k.box(p+Y*.421+Z*.043,Vector3(3.651,.626,.081),SHADE)
	for i in 23:
		k.box(p+Vector3((i-11)*.156,.42,.088),Vector3(.121,.671,.067),ZINC if radio else WOOD)
	k.glow(p+Y*.78+Z*.137,Vector3(3.65,.043,.023),light)
	k.halo(p+Y*.026+Z*.656,X*2.175,Z*1.548,light,.265)
	for i in 3:
		var at := p+X*1.216*(i-1)
		k.pane(at+Y*1.548-Z*.729,X*.581,Y*.645,Color("34596c") if radio else Color("bd6633"))
		k.glow(at+Y*2.145-Z*.539,Vector3(1.117,.046,.064),light)
		for j in 2:
			var shelf := at+Y*(1.288+j*.405)-Z*.503
			k.box(shelf,Vector3(1.191,.064,.428),ZINC if radio else BRONZE)
			for n in 5:
				var pack := shelf+X*(n-2)*.205-Z*.029
				var tone:Color = [CREAM,trim,BRONZE,TEAL,STEEL][(i+j+n)%5]
				k.box(pack+Y*.149,Vector3(.175,.233,.153),tone)
				k.box(pack+Y*.198+Z*.08,Vector3(.103,.047,.019),SHADE)
		if radio: _receiver(k,at+Y*.876-Z*.116,i)
		else: _bread(k,at+Y*.899-Z*.143,i)
	for side:int in [-1,1]:
		var post := p+X*1.846*side
		k.box(post+Y*1.339-Z*.052,Vector3(.127,2.677,.156),SHADE)
		k.box(post+Y*1.462-Z*.436,Vector3(.068,2.56,.751),trim)
		k.glow(post+Y*1.519+Z*.041,Vector3(.037,1.129,.021),light)
		k.beam(post+Y*1.88,post+Y*2.409+Z*.531,.038,BRONZE)
	# Rolled awning above the serving window and a high, double-sided blade.
	k.box(p+Y*2.722-Z*.424,Vector3(4.041,.236,1.103),SHADE)
	for j in 17:
		var x := (j-8)*.234
		var hue := trim if radio or j%3!=1 else CREAM
		k.box(p+Vector3(x,2.525,.298),Vector3(.231,.053,1.006),hue,Vector3(.372,0,0))
		k.box(p+Vector3(x,2.248,.761),Vector3(.23,.218,.053),hue)
	k.box(p+Y*2.137+Z*.766,Vector3(4.026,.049,.061),BRONZE)
	k.glow(p+Y*2.107+Z*.761,Vector3(3.84,.029,.05),WHITE)
	k.halo(p+Y*2.112+Z*.776,X*2.5,Y*.622,light,.31)
	var badge := p+Vector3(1.447,2.77,.836)
	k.tube(badge-Z*.191,badge,.649,.649,SHADE,32)
	k.tube(badge,badge+Z*.046,.583,.583,trim,32)
	_arc(k,badge+Z*.055,.553,.025,0,TAU,light)
	badge += Z*.063
	if radio:
		k.pane(badge-Y*.119,X*.026,Y*.23,WHITE)
		k.lit.ell(badge+Y*.07,Vector3(.074,.074,.016),WHITE,Vector3.ZERO,8)
		for side:int in [-1,1]:
			var center := PI*.5*(1-side)
			for r:float in [.219,.38]:
				_arc(k,badge+Y*.051,r,.045,center-.835,center+.835,AQUA)
	else:
		k.pane(badge-Y*.13,X*.322,Y*.101,SAFFRON)
		k.lit.ell(badge-Y*.037,Vector3(.338,.154,.031),SAFFRON,Vector3.ZERO,12)
		for j in 3:
			k.pane(badge+Vector3((j-1)*.151,.026,.043),X*.026,Y*.073+X*.029,WOOD)
			k.pane(badge+Vector3((j-1)*.101,.261,.043),X*.021,Y*.086-X*.029,WHITE)
	k.halo(badge+Z*.09,X*.959,Y*.939,light,.315)
	for i in 4:
		var lamp := p+Vector3((i-1.5)*.847,1.954,.19)
		k.beam(lamp,lamp+Y*.467,.012,SHADE)
		k.tube(lamp,lamp+Y*.125,.139,.057,BRONZE,8)
		k.lit.ell(lamp-Y*.044,Vector3(.089,.091,.089),WHITE,Vector3.ZERO,6)
		k.halo(lamp-Y*.026+Z*.109,X*.358,Y*.362,light,.408)

func _arc(k:Kit,p:Vector3,r:float,w:float,start:float,end:float,tint:Color) -> void:
	var n := maxi(8,ceili((end-start)*4.0))
	for j in n:
		var a := X.rotated(Z,lerpf(start,end,float(j)/n))
		var b := X.rotated(Z,lerpf(start,end,float(j+1)/n))
		k.lit.quad(p+a*r,p+b*r,p+b*(r-w),p+a*(r-w),tint)

func _bread(k:Kit,p:Vector3,index:int) -> void:
	k.box(p,Vector3(1.049,.048,.452),BRONZE)
	for j in 4:
		var loaf := p+X*(j-1.5)*.241+Y*.093
		k.pot(loaf,Vector3(.115,.099,.211),SAFFRON.darkened(.115*index),8)
		for n in 3:
			k.box(loaf+Y*.089+Z*(n-1)*.084,Vector3(.136,.018,.024),CREAM,Vector3(0,-.33,0))

func _receiver(k:Kit,p:Vector3,index:int) -> void:
	var shell:Color = [BRONZE,TEAL,ZINC][index]
	k.box(p+Y*.217,Vector3(.818,.408,.319),shell)
	var face := p+Z*.171+Y*.221
	k.tube(face-X*.213-Z*.021,face-X*.213+Z*.014,.164,.164,SHADE,14)
	for i in 6: k.pane(face-X*.213+Y*(i-2.5)*.039+Z*.024,X*.11,Y*.006,ZINC)
	k.pane(face+X*.156+Y*.058,X*.167,Y*.066,AQUA)
	for i in 3:
		var knob := face+X*(.041+i*.121)-Y*.086
		k.tube(knob-Z*.034,knob+Z*.035,.052,.048,SHADE,8)
	k.beam(p+Y*.418+X*.277,p+Y*.843+X*.434,.011,STEEL)

# A clinker-built launch tied alongside the south rail. The chine, waterline
# and cap rail follow the same tapered profile, including the rise at the bow.
func _skiff(k:Kit,c:Vector3) -> void:
	var profiles := [
		Vector3(-1.94,.382,.285),Vector3(-1.72,.576,.309),
		Vector3(-1.30,.657,.298),Vector3(-.41,.696,.294),
		Vector3(.339,.659,.319),Vector3(.967,.555,.371),
		Vector3(1.478,.389,.421),Vector3(1.962,.109,.497),
		Vector3(2.047,.032,.511)]
	for side:int in [-1,1]:
		var rails:Array[Vector3] = []
		var foot:Array[Vector3] = []
		for step:Vector3 in profiles:
			var gunwale := c+Vector3(step.x,step.z,side*step.y)
			var keel := c+Vector3(.967*step.x,-.092,side*step.y*.788)
			if not rails.is_empty():
				var last := rails[-1]
				var base := foot[-1]
				k.quad(base,keel,gunwale,last,TEAL)
				k.quad(base.lerp(last,.67)+Z*side*.008,keel.lerp(gunwale,.67)+Z*side*.008,gunwale+Z*side*.008,last+Z*side*.008,CREAM)
				k.quad(keel,base,Vector3(base.x,base.y,c.z),Vector3(keel.x,keel.y,c.z),WOOD)
				k.tube(last,gunwale,.043,.043,BRONZE,6)
				k.beam(last-Y*.083+Z*.026*side,gunwale-Y*.083+Z*.026*side,.026,SHADE)
				k.quad(last-X*.01,last-Z*.091*side,gunwale-Z*.091*side,gunwale,BRONZE)
			rails.append(gunwale)
			foot.append(keel)
		for i in [0,8]:
			k.quad(foot[i],rails[i],rails[i]-Z*(rails[i].z-c.z),foot[i]-Z*(foot[i].z-c.z),TEAL)
	for j in 13:
		var q := c+X*(j*.241-1.636)+Y*.091
		k.box(q,Vector3(.232,.058,1.008-.023*pow(maxf(0,j-7),2)),WOOD.lightened(.047*(j%3)))
	for j in 3:
		var seat := c+X*(j*.88-1.297)+Y*.224
		k.box(seat,Vector3(.33,.076,1.235-.05*j),BRONZE)
		k.box(seat+Y*.04,Vector3(.263,.038,1.097-.05*j),CREAM)
	for side:int in [-1,1]:
		var peg := c+Vector3(side*1.334,.397,-.473)
		var rail := Vector3(-1.193-1.072*(1 if side==1 else 4),.267,4.72)
		k.tube(peg-Y*.242,peg,.042,.046,ZINC,6)
		k.timber.tube([peg,peg.lerp(rail,.48)-Y*.211,rail],[.026],CREAM,6)
		k.pot(c+X*(side*1.09)+Z*.651+Y*.159,Vector3(.121,.217,.122),CREAM,7)
	var stern := c-X*1.879
	k.box(stern+Y*.216,Vector3(.302,.579,.219),SHADE)
	k.pot(stern+Y*.481,Vector3(.243,.129,.208),ZINC,8)
	k.beam(stern+Y*.443,stern+X*.493+Y*.536,.028,SHADE)
	var beacon := c+Vector3(1.872,.492,0)
	k.tube(beacon,beacon+Y*.255,.039,.026,SHADE,7)
	k.lit.ell(beacon+Y*.276,Vector3(.066,.091,.066),SAFFRON,Vector3.ZERO,7)
	k.halo(beacon+Y*.286,(X-Z)*.321,Y*.374,SAFFRON,.5)
	k.halo(beacon-Y*beacon.y-Y*.816,X*.676,Z*.794,GLOW,.26)
	var ring := c+Vector3(1.204,.386,.012)
	for j in 16:
		var a := X.rotated(Y,j*TAU/16.0)
		var b := X.rotated(Y,(j+1)*TAU/16.0)
		k.tube(ring+a*.274,ring+b*.274,.077,.077,PINK if j%4<3 else WHITE,6)

# Slender alder trees break up the repeating windows at the water's edge.
func _alder(k:Kit,p:Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(6541.0+79.47*p.z)
	var trunk := p+Vector3(-.086,2.155,.046)
	k.tube(p,trunk,.109,.069,Color("625347"),8)
	for i in 7:
		var v := X.rotated(Y,2.399*i)
		var limb := trunk+v*(.68-.062*i)+Y*(.227+.156*i)
		var next := limb+v*.279+Y*.327
		k.beam(trunk-Y*.295,limb,.042,WOOD.darkened(.389))
		k.tube(limb,next,.033,.01,WOOD.darkened(.345),5)
		k.pot(next,Vector3(.373,.373,.413),Color("29534a"),5)
		for leaf in 42:
			var rad := X.rotated(Y,rng.randf()*TAU)
			var pitch := rng.randf_range(-1.09,1.454)
			var d := rad*cos(pitch)+Y*sin(pitch)
			var a := next+d*rng.randf_range(.20,.489)
			var b := a+d*.283-Y*.087
			var r := rad.cross(Y)*rng.randf_range(.068,.154)
			var middle := (a+b)*.5+Y*.058
			var tone := Color("355139").lerp(Color("97ad49"),.47+.34*sin(pitch)+.15*rng.randf())
			k.quad(a,middle+r,b,middle-r,tone)
