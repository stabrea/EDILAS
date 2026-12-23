extends Node3D
## The high concourse. All architecture is drawn in metres against the
## campaign's walkable cells. Passengers and the glidecar share the campaign clock.
const State = preload("res://core/state.gd")
const Signs = preload("res://pilgrimage3d/shop_signs.gd")
const Figure = preload("res://pilgrimage3d/figures.gd")
const BATCH = preload("res://pilgrimage3d/arena_grounds_batch.gd")
const LAB := Vector3(-4,0,-2)
const STOP := Vector3(0,0,-3)
const SHOP := Vector3(4,0,-2)
const EXIT := Vector3(0,0,4)
const NIGHT := Color("142238")
const SLATE := Color("435779")
const STEEL := Color("95b6c9")
const ROSE := Color("ff578c")
const COPPER := Color("c67642")
const GOLD := Color("ffd178")
const PAPER := Color("ffe6c3")
const CREAM_TEA := Color("eed398")
const JADE := Color("59ffc9")
const ICE := Color("67edff")
const PLUM := Color("77529d")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const OUT := Vector3(0.70710678,0,0.70710678)
const EAST := Vector3(0.70710678,0,-0.70710678)

# Each batch has at most one lit mesh, one night-colour surface and one
# vertex-faded additive surface. No per-window lights or full-screen reads.
class Kit extends BATCH:
	var haze := Surface.new()
	static var mist: StandardMaterial3D

	func patch(c: Vector3, u: Vector3, v: Vector3, tint: Color) -> void:
		lit.quad(c-u-v,c+u-v,c+u+v,c-u+v,tint)

	func line(a: Vector3,b: Vector3,width: float,tint: Color) -> void:
		var side := (b-a).cross(Vector3.UP).normalized()*width*.5
		lit.quad(a-side,b-side,b+side,a+side,tint)

	func neon(a: Vector3,b: Vector3,radius: float,tint: Color) -> void:
		lit.tube([a,b],[radius,radius],tint,5)

	func halo(c: Vector3,u: Vector3,v: Vector3,col: Color,strength: float) -> void:
		var dir := u.cross(v).normalized()
		var i := haze._verts.size()
		haze._v(c,dir,Color(col,strength))
		for step in 16:
			var a := step*TAU/16.0
			haze._v(c+u*cos(a)+v*sin(a),dir,Color(col,0.0))
			haze._face(i,i+1+step,i+1+((step+1)%16))

	func light_pool(c: Vector3,tint: Color,wide: float,deep: float,strength: float) -> void:
		halo(c+Y*.033,X*wide,Z*deep,tint,strength)

	func glint(c: Vector3,tint: Color,radius: float) -> void:
		halo(c+OUT*.012,EAST*radius,(Y-OUT)*(.707*radius),tint,.32)

	func arc(c: Vector3,radius: float,band: float,first: float,last: float,tint: Color) -> void:
		var steps := maxi(3,ceili(absf(last-first)*radius*5))
		for i in steps:
			var a := X.rotated(Y,lerpf(first,last,float(i)/steps))
			var b := X.rotated(Y,lerpf(first,last,float(i+1)/steps))
			lit.quad(c+a*(radius-band),c+a*radius,c+b*radius,c+b*(radius-band),tint)

	func meshes() -> Array[ArrayMesh]:
		var layers := bake(true)
		layers[2] = haze.finish()
		if layers[2].get_surface_count():
			if not mist:
				mist = StandardMaterial3D.new()
				mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mist.vertex_color_use_as_albedo = true
				mist.vertex_color_is_srgb = true
				mist.cull_mode = BaseMaterial3D.CULL_DISABLED
				mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mist.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			layers[2].surface_set_material(0,mist)
		return layers

static var _cache: Dictionary = {}
var _train: Node3D
var _taxis: Array[Node3D] = []
var _display: Node3D
var _orbit: Node3D
var _chef: Node3D
var _keeper := Figure.new()
var _commute := preload("res://pilgrimage3d/commute.gd").new()
var _last := -1.0
var _route := "normal"
var _lamp: OmniLight3D
var _pulse: Node3D
var _rail: Node3D

func _init() -> void:
	_place("Below",_city,false)
	_place("Concourse",_plaza)
	_place("Viaduct",_track,false)
	_place("Laboratory",_laboratory).position = LAB
	_place("NightKitchen",_kiosk).position = SHOP
	_place("Exchange",_exchange).position = STOP
	_train = _place("Tram",_tram,false)
	add_child(_commute)
	_commute.mount(_train)
	for i in 4:
		var cab := _place("Courier"+str(i%2),_vehicle.bind(i%2),false)
		cab.name = "Courier"+str(i)
		_taxis.append(cab)
	_display = _place("RouteModel",_vehicle.bind(1),false)
	_display.scale = Vector3.ONE*.43
	_orbit = _place("Orrery",_hologram,false)
	_chef = _place("KitchenSpirit",_cook,false)
	_keeper.name = "Researcher"
	_keeper.configure("elena",false)
	_keeper.position = LAB+Vector3(-.13,0,-.24)
	_keeper.rotation.y = .37
	add_child(_keeper)
	_set_time(0.0)

func _place(key: String, draw: Callable, shadows := true) -> Node3D:
	if not _cache.has(key):
		var kit := Kit.new()
		draw.call(kit)
		_cache[key] = kit.meshes()
	var host := Node3D.new()
	host.name = key
	add_child(host)
	var layers: Array[ArrayMesh] = _cache[key]
	for i: int in layers.size():
		if not layers[i].get_surface_count(): continue
		var item := MeshInstance3D.new()
		item.mesh = layers[i]
		item.name = ["Structure","Lights","Halos"][i]
		if i!=0 or not shadows:
			item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.add_child(item)
	return host

func sync(s: State,reduced: bool) -> void:
	var t:=0.0 if reduced else s.elapsed
	_set_time(t)
	var route:=preload("res://world/crossings.gd").circuit(s)
	_commute.sync(s,t,route,reduced)
	var blue:=route=="rail"
	var target:=Vector3(0,0,-4.46) if blue else SHOP
	if _route!=route:
		_route=route
		if _rail: _rail.hide()
		if route!="normal":
			var key:="RailPower" if blue else "DinerPower"
			_rail=get_node_or_null(key) as Node3D
			if not _rail: _rail=_place(key,_wire.bind(blue,target),false)
			_rail.show()
			if not _lamp:
				_lamp=OmniLight3D.new()
				_lamp.omni_range=3.4
				add_child(_lamp)
				_pulse=_place("Current",_spark,false)
			_lamp.light_color=ICE if blue else Color("ff9d49")
			_lamp.position=(STOP if blue else SHOP)+Vector3(0,1.52,.57)
		if _lamp:
			_lamp.visible=route!="normal"
			_pulse.visible=route!="normal"
	if route!="normal":
		_lamp.light_energy=1.5+.08*sin(t*3.0)
		_pulse.position=STOP.lerp(target,.52 if reduced else fposmod(t*.63,1.0))+Y*.074

func pose_rider(actor:Node3D,s:State,reduced:bool) -> void:
	_commute.pose_rider(actor,s,reduced)

func _spark(k: Kit) -> void:
	k.glow(Vector3.ZERO,Vector3(.091,.047,.091),PAPER)

func _wire(k: Kit,blue: bool,target: Vector3) -> void:
	var tint:=ICE if blue else GOLD
	var side:=STOP.direction_to(target).cross(Y)
	for sign_value: float in [-1,1]:
		var offset:=side*sign_value*.113+Y*.026
		k.line(STOP+offset,target+offset,.06,tint)
	var station:=STOP if blue else SHOP
	for i in 4: k.arc(station+Y*.048,.88,.076,i*PI*.5,i*PI*.5+1.42,tint)
	k.light_pool(station,tint,1.84,1.64,.56)

func _set_time(t: float) -> void:
	if _last==t: return
	_last = t
	# Brake into the platform, hold for boarding, then gather speed. Both
	# ends of the loop are well beyond the farthest view of the viaduct.
	var phase := fposmod(t+8.0,16.0)-8.0
	var run := maxf(absf(phase)-1.75,0.0)
	_train.position = Vector3(1.0+signf(phase)*run*run*.85,1.42,-5.86)
	for i: int in _taxis.size():
		var cab := _taxis[i]
		var pos := fposmod(t*(2.94+i*.54)+23.0+i*11.9,44.0)-22.0
		var bob := sin(t*2.8+i)*.075
		match i:
			0:
				cab.position = Vector3(pos,-1.3+bob,6.02)
			1:
				cab.position = Vector3(-7.86,3.30+bob,-pos)
				cab.rotation.y = PI*.5
			2:
				cab.position = Vector3(8.55,-.34+bob,pos)
				cab.rotation.y = -PI*.5
			3:
				cab.position = Vector3(-pos,4.41+bob,-8.14)
				cab.rotation.y = PI
		cab.rotation.x = sin(t*1.17+i)*.043
	_orbit.position = LAB+Vector3(.29,1.42+.044*sin(t*2.2),.24)
	_orbit.rotation.y = t*.85
	_display.position = STOP+Y*(1.29+.085*sin(t*2.42))
	_display.rotation.y = -.2+t*.40
	_chef.position = SHOP+Vector3(-.17,1.49+.056*sin(2.37*t),-.15)
	_chef.rotation.y = .34+.34*sin(t*1.08)
	_keeper.pose(t,0,"idle",0)

func _plaza(k: Kit) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 437514
	# Broad limestone and zinc flags, with alternating seams along the aisles.
	k.box(Vector3(0,-.435,0),Vector3(13.65,.81,9.80),NIGHT)
	for z in range(-4,5):
		for x in range(-6,7):
			var c := Vector3(x,0,z)
			var shade := Color("59708b") if absi(x)==6 or absi(z)==4 else Color("8295a6")
			if absi(x)<2 or z==-1:
				shade = Color("aa9e99")
			k.panel(x,z,.987,.987,-.01,shade.darkened(rng.randf_range(.03,.14)))
			k.panel(x,z+.476,.96,.023,-.008,shade.lightened(.12))
			if absi(x) in [2,5] and z>=1:
				var trim := x-.42*signi(x)
				k.panel(trim,z,.067,.98,-.006,NIGHT)
				k.patch(Vector3(trim,-.002,z),X*.012,Z*.448,COPPER)
				k.patch(Vector3(trim,-.002,z+.344),(X+Z)*.058,(X-Z)*.058,GOLD)
			if absi(x) in [3,4] and z in [2,3]:
				var mid := Vector3(x,-.006,z)
				var sign_x := signi(x)
				var sign_z := 1 if z==3 else -1
				var turn := sign_x*(1.0 if absi(x)==3 else -1.0)
				# Inlaid chevrons in the impact plates at each landing bay.
				var along := X*turn
				var down := Z*sign_z
				for n in 3:
					var corner := mid+along*(.37-.15*n)-down*.37
					k.line(corner,corner-along*.37+down*.37,.061,SLATE)
					k.line(corner-along*.37+down*.37,corner+down*.74,.061,SLATE)
			if (x+z)%2==0:
				for side: float in [-1,1]:
					k.panel(x+side*.42,z-.42,.038,.038,-.007,NIGHT)
			if absi(x)==6:
				for j: int in 5:
					k.panel(x,z-.24+j*.12,.42,.062,-.004,NIGHT)
	for side: float in [-1,1]:
		for flip: bool in [false,true]:
			var sideward := X if flip else Z
			var axis := Z if flip else X
			var length := 9.7 if flip else 13.54
			var border := sideward*(6.59 if flip else 4.59)*side
			k.box(border-Y*.045,axis*length+Y*.17+sideward*.18,STEEL)
			k.box(border-Y*.34+sideward*.17*side,axis*length+Y*.46+sideward*.13,SLATE)
			k.glow(border-Y*.31+sideward*.245*side,axis*length+Y*.047+sideward*.028,ICE)
			var height := .76 if side<0 else .22
			for i in range(-4 if flip else -6,5 if flip else 7):
				if (side>0 and not flip and i==0) or (side<0 and flip and i==-1): continue
				var p := border+axis*i
				k.box(p+Y*(height*.5),Y*height+X*.108+Z*.108,NIGHT)
				k.glow(p+Y*height,Vector3(.14,.043,.14),GOLD if i%3==0 else ICE)
				k.box(p-Y*.52+sideward*side*.11,Vector3(.21,.71,.21),NIGHT)
			if side<0 and flip:
				for pair:Vector2 in [Vector2(-6.72,-1.40),Vector2(-.22,6.72)]:
					var support:=border+X*(pair.x+pair.y)*.5
					var width:=pair.y-pair.x
					k.box(support+Y*(height-.025),X*width+Y*.064+Z*.073,COPPER)
					k.glow(support+Y*.42,X*width+Y*.021+Z*.024,ICE.darkened(.20))
			elif side<0:
				k.box(border+Y*(height-.025),axis*length+Y*.064+sideward*.073,COPPER)
				k.glow(border+Y*.42,axis*length+Y*.021+sideward*.024,ICE.darkened(.20))
			else:
				k.glow(border-Y*.15+sideward*.27,axis*length+Y*.029+sideward*.041,GOLD)
				for i: int in [-1,1]:
					var anchor := border+axis*(i*length*.294)
					var span := axis*(length*.38)
					k.box(anchor+Y*.142,span+Y*.065+sideward*.078,NIGHT)
					k.glow(anchor+Y*.18,span+Y*.021+sideward*.052,ICE.darkened(.29))
			if not flip:
				for col: int in [-4,4]:
					var point := border+X*col-Y*.65
					k.box(point-Y*1.4,Vector3(.62,2.81,.41),SLATE)
					k.box(point-Y*2.31,Vector3(1.05,.28,.5),NIGHT)
					k.glow(point-Y*2.21,Vector3(1.06,.072,.53),ROSE)
					k.box(point-Y*4.13,Vector3(.68,3.52,.44),NIGHT)
					for i in 2:
						var dx := i*.31-.155
						k.patch(point+Vector3(dx,-1,.222),X*.033,Y*.88,ICE)
	# Brass wayfinding rose, with one colour for each destination.
	var hub := Vector3(0,.007,.54)
	k.tube(hub-Y*.037,hub,1.10,1.10,NIGHT,40)
	k.ring(hub+Y*.004,1.045,.046,COPPER)
	k.arc(hub+Y*.008,.75,.024,0,TAU,GOLD)
	for i in 8:
		var along := X.rotated(Y,i*PI*.25)
		var across := along.cross(Y)
		var a := hub+Y*.013
		var b := a+along*(.94 if i%2==0 else .63)
		var mid := a+along*.23
		k.lit.tri(a,mid+across*.113,b,GOLD)
		k.lit.tri(a,b,mid-across*.113,COPPER)
		k.arc(hub+Y*.008,1.142,.028,i*PI*.25+.03,(i+1)*PI*.25-.03,ICE if i%2 else GOLD)
	for i in 3:
		var p: Vector3 = [LAB,STOP,SHOP][i]
		var tint: Color = [JADE,ICE,ROSE][i]
		var joint := Vector3(p.x,0,.54)
		if i!=1: _circuit(k,hub,joint,tint)
		_circuit(k,hub if i==1 else joint,p,tint)
		for j in 4:
			k.arc(p+Y*.013,1.045,.048,j*PI*.5+.06,(j+1)*PI*.5-.06,tint)
		k.light_pool(p,tint,1.66,1.52,.34)
	# The gate is at the southern lip. Keep the entire arrival path flush.
	k.line(EXIT-X*.83,EXIT+X*.83,.48,NIGHT)
	for i in 3:
		var a := EXIT+Y*.014-Z*(.37*i-.1)
		k.line(a-X*.45-Z*.225,a,.086,GOLD)
		k.line(a,a+X*.45-Z*.225,.086,GOLD)
	k.light_pool(EXIT,GOLD,1,.76,.20)
	# Batch the fixed station glows into the concourse. This keeps the
	# passengers and glidecar within the same visible surface budget.
	k.light_pool(LAB+Z*.22,JADE,.94,1.04,.26)
	k.light_pool(STOP,ICE,1.4,1.3,.28)
	k.halo(STOP+Y*.904,X*.53,Z*.53,ICE,.61)
	k.glint(SHOP+Vector3(.236,2.452,-.277)+OUT*.04,ROSE,.454)
	k.light_pool(SHOP+Z*.27,ROSE,1.38,1.27,.34)
	_beacon(k)

func _beacon(k: Kit) -> void:
	# Projection cabinet, bolted outside the west railing. The potion icon
	# doubles as a landmark when approaching from behind the laboratory.
	var stem := Vector3(-6.83,0,-.38)
	k.box(stem+Y*1.06,Vector3(.263,2.32,.303),NIGHT)
	k.box(stem+Y*1.79,Vector3(.246,1.50,1.1),SLATE)
	k.box(stem+Y*1.82,Vector3(.258,1.39,.99),NIGHT)
	var face := stem+X*.145+Y*1.78
	for side: float in [-1,1]:
		k.patch(face+Y*.641*side,Y*.021,Z*.51,JADE)
		k.patch(face+Z*.476*side,Z*.022,Y*.64,JADE)
	var shape := [Vector2(-.137,.363),Vector2(.137,.363),Vector2(.137,.181),Vector2(.364,-.305),Vector2(.317,-.401),Vector2(-.327,-.401),Vector2(-.365,-.307),Vector2(-.137,.181)]
	for i in shape.size():
		var a: Vector2 = shape[i]
		var b: Vector2 = shape[(i+1)%shape.size()]
		k.neon(face+Z*a.x+Y*a.y,face+Z*b.x+Y*b.y,.024,PAPER)
	k.patch(face-Y*.214,Z*.235,Y*.102,JADE)
	for i in 3:
		k.patch(face+Y*(.046*i)-Z*(.08*sin(2*i)),Y*.034,Z*.027,JADE)
	k.glint(face+X*.053,JADE,.792)
	k.light_pool(stem+X*.84,JADE,.636,1.51,.21)

func _circuit(k: Kit,a: Vector3,b: Vector3,tint: Color) -> void:
	var dir := a.direction_to(b)
	var offset := dir.cross(Y)*.078
	var start := a+dir*(1.19 if a.x==0 else -.1)
	var end := b-dir*(1.13 if b.z<0 else -.10)
	k.line(start,end,.211,NIGHT)
	k.line(start+Y*.005,end+Y*.005,.043,tint)
	k.line(start+offset+Y*.005,end+offset+Y*.005,.023,COPPER)
	for j in 4:
		var at := start.lerp(end,.10+.26*j)+Y*.009
		k.line(at-offset,at+offset,.036,tint)

# In the distance we see only roofs, east and south elevations. All skyline
# lights and the haze between rows occupy one depth-tested, unshaded batch.
func _city(k: Kit) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4823
	k.patch(Vector3(0,-14,0),X*74,Z*74,Color("34305b"))
	# Successive layers at the foot of the tower. A narrow deep lane of
	# light remains visible between the foundations beneath the travellers.
	for i in range(-4,5):
		for j in range(-3,4):
			var p := Vector3(i*1.78,rng.randf_range(-10.69,-6.87),j*1.91)
			var ink := Color("487898") if (i+j)%3 else Color("935590")
			_tower(k,p,.718,Color("2c325b"),ink,rng,true)
			k.patch(p-Y*2.98+Z*.713,X*.716,Y*2.70,Color("1d2548"))
			k.patch(p-Y*2.98+X*.713,Z*.716,Y*2.70,Color("182044"))
			k.patch(p+Y*.014,X*.343,Z*.159,ink)
	for i in 4:
		var a := Vector3(-18,-6.08,i*2.615-.82)
		k.line(a,a+X*35,.22,Color("27365a"))
		k.line(a+Y*.01,a+Y*.01+X*35,.071,Color("49abc9") if i%2 else Color("b96388"))
	for ix in range(-7,6):
		for iz in range(-7,6):
			var x := ix*3.75+rng.randf_range(-.3,.3)
			var z := iz*3.75+rng.randf_range(-.3,.3)
			if absf(x)<8.5 and absf(z)<6.25: continue
			if x+z>17.0 or absf(x-z)>30 or x+z< -28: continue
			# Keep a full one-block flight corridor behind the track. The west
			# delivery lane crosses the viaduct above the train's roof.
			if iz==-2: continue
			var behind := x < -8.5 or z < -6.25
			var top := rng.randf_range(-6.2,-2.52)
			if behind:
				top = rng.randf_range(-2.2,4.5)
				if x+z>3: top = minf(top,1.35)
			var radius := rng.randf_range(.91,1.48)
			var tint: Color = [ICE,GOLD,ROSE,JADE,Color("b29af8")][rng.randi_range(0,4)]
			var center := Vector3(x,top,z)
			var dim := clampf(.04+absf(top)*.034+maxf(0,-x-z)*.012,0,.68)
			var hull := Color("101d35").lerp(Color("64568e"),dim)
			var ink := tint.lerp(Color("554c7d"),dim)
			_tower(k,center,radius,hull,ink,rng)
			if rng.randf()<.42:
				_tower(k,center+Y*.51,radius*.64,hull.lightened(.05),ink,rng,true)
				if rng.randf()<.65:
					var tip := center+Y*1.73
					k.patch(center+Y*1.1,EAST*.035,Y*.62,hull)
					k.patch(tip,EAST*.048,Y*.1,ink)
					k.glint(tip,ink,.26)
			if not behind:
				var beacon := center+Y*.046
				k.patch(beacon,X*(radius*.687),Z*.047,ink.darkened(.16))
				k.patch(beacon,X*.035,Z*(radius*.701),ink.darkened(.16))
				k.arc(beacon+Y*.014,radius*.56,.046,0,TAU,ink.darkened(.19))
				k.light_pool(beacon,ink,radius*.95,radius*.95,.25)
	# Travelling beneath the concourse, skyline traffic follows the old
	# aqueduct. A broad curve breaks the straight lines of the commercial belt.
	var center := Vector3(-5,-3.40,-5)
	for i in 50:
		var u := X.rotated(Y,-.75*PI+PI*i/50.0)
		var v := X.rotated(Y,-.75*PI+PI*(i+1)/50.0)
		k.lit.quad(center+u*13,center+u*14,center+v*14,center+v*13,Color("283c5e"))
		for d: float in [13.04,13.94]:
			k.line(center+Y*.014+u*d,center+Y*.014+v*d,.072,Color("5892ac"))

func _tower(k: Kit,cap: Vector3,r: float,hull: Color,tint: Color,rng: RandomNumberGenerator,spire := false) -> void:
	var drop := .55 if spire else 14.0+cap.y
	k.patch(cap,X*r,Z*r,hull.lightened(.096))
	k.patch(cap+Y*.015,X*(r-.095),Z*(r-.095),hull)
	for front: Vector3 in [X,Z]:
		var across := front.cross(Y)
		var p := cap+front*r
		k.patch(p-Y*drop*.5,across*r,Y*drop*.5,hull.darkened(.19 if front==X else .09))
		var facade := p+front*.016
		k.patch(facade-Y*.147,across*r*.94,Y*.034,tint)
		if spire: continue
		var pitch := rng.randf_range(.42,.64)
		var lights := mini(8 if cap.length()>14.0 else 11,floori(drop/pitch)-1)
		for j in lights:
			var row := facade-Y*(.52+j*pitch)
			var slit := pitch*rng.randf_range(.064,.17)
			if j%5==3:
				k.patch(row,across*r*.85,Y*slit,tint.darkened(.42))
				continue
			for q in 4:
				if rng.randf()<.47: continue
				var window := row+across*r*(q-1.5)*.438
				k.patch(window,across*r*.147,Y*slit,tint.darkened(rng.randf_range(.13,.49)))
		if rng.randf()<.52:
			var mid := facade-across*(r-.13)-Y*drop*.48
			k.patch(mid,across*.052,Y*drop*.48,tint.darkened(.33))
		if rng.randf()<.397:
			var ad := facade+front*.039+across*(.53*r)-Y*1.54
			k.patch(ad,across*.307,Y*1.151,tint.darkened(.48))
			k.patch(ad+front*.01,across*.258,Y*1.09,hull.darkened(.41))
			for n in 4:
				var bead := ad+Y*(n-.5)*.479-Y*.43+front*.025
				k.patch(bead,(across+Y)*.096,(across-Y)*.096,tint)
				if n%2==0: k.patch(bead+front*.012,across*.061,Y*.063,hull)
			k.halo(ad+front*.091,across*.771,Y*1.86,tint,.192)

func _track(k: Kit) -> void:
	# A short fan of steps runs from the platform to the first carriage.
	for step in 9:
		var p:=Vector3(-.81,step*.177+.083,-4.26-step*.106)
		k.box(p,Vector3(1.12,.177,.16),SLATE)
		k.glow(p+Vector3(0,.082,.08),Vector3(1.09,.018,.024),GOLD)
	var start := Vector3(0,1.09,-5.86)
	k.box(start,Vector3(60,.37,1.65),NIGHT)
	for side: float in [-1,1]:
		var lip := start+Z*(.805*side)
		k.box(lip,Vector3(60,.25,.086),STEEL)
		k.glow(lip+Z*.053,Vector3(60,.052,.034),ICE)
		k.box(start+Y*.245+Z*(side*.44),Vector3(60,.14,.14),SLATE)
	for i in range(-6,7):
		var post := start+X*(4*i+2)
		k.box(post-Y*5.42,Vector3(.62,10.55,.78),SLATE)
		k.box(post-Y*.34,Vector3(.98,.38,1.68),SLATE)
		k.box(post-Y*.61,Vector3(.82,.17,1.15),COPPER)
		for s: float in [-1,1]:
			k.box(post+Vector3(.82*s,-.76,0),Vector3(.20,1.75,.63),STEEL,Vector3(0,0,-s*.76))
		for h in 5:
			k.patch(post+Z*.407-Y*(1.4+.60*h),X*.108,Y*.145,ICE.darkened(.17))
	# High arches and the illuminated station sunburst.
	for side: float in [-1,1]:
		var p := Vector3(2.25*side,0,-4.93)
		k.box(p+Y*1.52,Vector3(.25,3.18,.223),NIGHT)
		k.glow(p+Y*1.68+Z*.12,Vector3(.069,2.52,.031),ICE)
		k.box(p+Y*3.02,Vector3(.41,.32,.34),COPPER)
		k.box(p+Y*2.97-Z*1.05,Vector3(.14,.15,2.14),COPPER)
		k.box(p+Y*2.59-Z*.31,Vector3(.13,1.18,.17),STEEL,Vector3(-.55,0,0))
	k.box(Vector3(0,3.12,-4.90),Vector3(4.73,.228,.171),NIGHT)
	k.glow(Vector3(0,3.14,-4.797),Vector3(4.6,.046,.03),GOLD)
	var emblem := Vector3(0,3.006,-4.732)
	k.box(emblem,Vector3(.727,.727,.085),SLATE,Vector3(0,0,PI*.25))
	k.patch(emblem+Z*.048,(X+Y)*.21,(Y-X)*.21,GOLD)
	k.patch(emblem+Z*.055,(X+Y)*.166,(Y-X)*.166,NIGHT)
	k.patch(emblem+Z*.061,(X*.84+Y)*.071,(Y-X*.84)*.071,ICE)
	k.glint(emblem+Z*.075,ICE,.48)

func _tram(k: Kit) -> void:
	for car in 2:
		var o := X*(float(car)-.5)*3.62
		k.box(o+Y*.18,Vector3(3.42,.335,1.15),PLUM.darkened(.55))
		k.box(o+Y*.49,Vector3(3.49,.426,1.192),Color("b83e54"))
		k.box(o+Y*.83,Vector3(3.31,.527,1.136),NIGHT)
		k.box(o+Y*1.14,Vector3(3.38,.134,1.20),PAPER)
		k.box(o+Y*1.24,Vector3(2.36,.108,.74),STEEL)
		for s: float in [-1,1]:
			k.box(o+X*s*.86+Y*1.305,Vector3(.51,.05,.58),SLATE)
			k.glow(o+Y*.29+Z*(.61*s),Vector3(3.4,.066,.025),GOLD)
			k.glow(o+Y*.659+Z*(.61*s),Vector3(3.32,.047,.024),PAPER)
			k.patch(o+Y*.842+X*(s*1.672),Z*.443,Y*.147,Color("5398be"))
			for side: float in [-1,1]:
				k.patch(o+Y*.467+X*(s*1.753)+Z*.386*side,Y*.073,Z*.081,ICE if s>0 else ROSE)
		for i in 8:
			var p := o+X*((i-3.5)*.395)+Y*.864+Z*.578
			if i in [3,4]:
				if car==0:
					k.patch(p-Y*.227+Z*.043,X*.202,Y*.46,NIGHT)
					continue
				k.box(p-Y*.183,Vector3(.34,.77,.063),STEEL)
				k.patch(p+Z*.036,X*.124,Y*.128,Color("267390"))
			else:
				k.patch(p,X*.161,Y*.145,Color("ffbc69"))
				k.patch(p+Y*.066+Z*.004,X*.155,Y*.065,Color("ffedb4"))
				if i%3:
					k.patch(p+Z*.007-Y*.085,X*.055,Y*.064,NIGHT)
					k.patch(p+Z*.007-Y*.013,X*.038,Y*.044,NIGHT)
	k.box(Y*.654,Vector3(.28,.77,.88),NIGHT)

func _vehicle(k: Kit,style: int) -> void:
	var paint := Color("e69751") if style else Color("349eac")
	var light := GOLD if style else ICE
	var shell := [[-.185,.65,.27,0,0],[-.086,.83,.356,0,0],[.062,.87,.365,.014,0],[.147,.68,.307,-.01,0]]
	k.timber.loft(shell,paint,12)
	k.timber.loft([[.125,.51,.297,-.075,0],[.303,.337,.203,-.143,0],[.337,.21,.148,-.17,0]],NIGHT,12)
	k.lit.loft([[.24,.42,.25,-.115,0],[.26,.392,.24,-.12,0]],Color("6fbdcf"),12)
	k.box(Vector3(-.143,.342,0),Vector3(.434,.045,.288),SLATE)
	for side: float in [-1,1]:
		var p := Z*side*.34
		k.box(p,Vector3(1.29,.095,.106),NIGHT)
		k.glow(p+Z*(.062*side),Vector3(.94,.041,.031),light)
		k.glow(Vector3(.737,0,.178*side),Vector3(.149,.089,.082),PAPER)
		k.glow(Vector3(-.714,0,.17*side),Vector3(.183,.083,.094),ROSE)
		k.neon(Vector3(-.78,0,.184*side),Vector3(-1.031,0,.184*side),.037,ICE)
		for ax: float in [-1,1]:
			var lift := p+X*(ax*.465)
			k.tube(lift-Y*.104,lift+Y*.074,.134,.12,SLATE,8)
			k.lit.loft([[-.135,.124,.124,lift.x,lift.z],[-.098,.131,.131,lift.x,lift.z]],ICE,8)

func _laboratory(k: Kit) -> void:
	var center := Vector3(0,.439,.267)
	k.box(center,Vector3(.98,.849,.38),NIGHT)
	k.box(center+Y*.427,Vector3(1.049,.106,.508),PAPER)
	k.box(center+Y*.394,Vector3(1.055,.044,.526),SLATE)
	k.box(center+Y*.234,Vector3(.996,.113,.417),STEEL)
	for i in 6:
		k.patch(center+Z*.20+X*(i-2.5)*.133-Y*.07,X*.038,Y*.152,JADE.darkened(.15+.19*(i%3)))
	for i in 3:
		var p := Vector3(.134*i-.362,.925,.35)
		var tint: Color = [JADE,ROSE,ICE][i]
		k.tube(p,p+Y*.187,.058,.052,SLATE,8)
		k.neon(p+Y*.034,p+Y*.136,.061,tint)
		k.tube(p+Y*.18,p+Y*.233,.04,.033,COPPER,8)
	k.tube(Vector3(.29,.922,.24),Vector3(.29,.978,.24),.177,.158,NIGHT)
	k.arc(Vector3(.29,.981,.24),.155,.043,0,TAU,JADE)

func _hologram(k: Kit) -> void:
	k.lit.loft([[-.216,.011,.011,0,0],[-.008,.145,.145,0,0],[.211,.011,.011,0,0]],JADE,6)
	for j in 2:
		var axis := X.rotated(Y,j*PI*.5)
		var other := Y.rotated(axis,.42)
		var points := []
		for i in 21:
			var a := i*TAU/20
			points.append(axis*(.288*cos(a))+other*(.159*sin(a)))
		k.lit.tube(points,[.009],GOLD if j else ICE,4)
	k.glint(Vector3.ZERO,JADE,.47)

func _exchange(k: Kit) -> void:
	k.timber.loft([[0,.54,.54,0,0],[.12,.58,.58,0,0],[.24,.44,.44,0,0],
		[.56,.32,.32,0,0],[.75,.562,.562,0,0],[.849,.57,.57,0,0]],SLATE,12)
	k.lit.loft([[.122,.595,.595,0,0],[.162,.57,.57,0,0]],GOLD,12)
	k.lit.loft([[.72,.556,.556,0,0],[.786,.58,.58,0,0]],ICE,12)
	k.tube(Y*.855,Y*.881,.501,.485,NIGHT,16)
	for i in 4:
		k.arc(Y*.888,.40,.045,i*PI*.5,i*PI*.5+1.22,ICE)
		k.arc(Y*.89,.28,.025,i*PI*.5+.21,i*PI*.5+1.45,GOLD)
	for side: float in [-1,1]:
		var stem := X*side*.427-Z*.195
		k.tube(stem+Y*.744,stem+Y*1.325,.066,.038,STEEL,6)
		k.neon(stem+Y*1.328,stem+Y*1.523,.04,ICE)

func _kiosk(k: Kit) -> void:
	# A lacquered automat serves under the old market's gold and red stripes.
	var tomato := Color("c33b50")
	k.box(Y*.382,Vector3(1.074,.758,.875),tomato)
	k.box(Y*.106,Vector3(1.12,.117,.914),COPPER)
	k.box(Y*.83,Vector3(1.23,.146,1.027),NIGHT)
	k.glow(Y*.873,Vector3(1.239,.037,1.034),ROSE)
	for face: Vector3 in [X,Z]:
		var along := Y.cross(face)
		var p := Y*.472+face*(.547 if face==X else .448)
		k.patch(p,along*.371,Y*.163,NIGHT)
		k.patch(p+face*.005,along*.329,Y*.113,Color("7d253d"))
		# Repeat the steaming bowl on the two counter fronts.
		var badge := p+face*.016
		k.patch(badge,along*.168,Y*.014,GOLD)
		k.lit.quad(badge-along*.14-Y*.022,badge+along*.14-Y*.022,badge+along*.066-Y*.10,badge-along*.066-Y*.10,ROSE)
		for m in 3:
			k.patch(badge+along*((m-1)*.067)+Y*.061,along*.011,Y*.03,GOLD)
	for i in 3:
		var p := Vector3(i*.336-.35,.90,.248)
		k.tube(p,p+Y*.137,.082,.157,PAPER,10)
		k.neon(p+Y*.132,p+Y*.146,.144,Color("f86c33"))
		for n: int in 3:
			k.pot(p+Y*.145+X*((n-1)*.065)+Z*.033,Vector3(.041,.041,.048),[GOLD,Color("58b849"),CREAM_TEA][n],5)
		for n in 2:
			k.tube(p-X*.044,p+Vector3(.17,.383,n*.046),.009,.013,COPPER,4)
	for s: float in [-1,1]:
		var p := Vector3(.492*s,.866,-.367)
		k.tube(p,p+Y*1.247,.039,.039,COPPER,6)
		k.neon(p+Y*.217,p+Y*.926,.043,ROSE)
	# The little canopy stays clear of the east viewing angle.
	for i: int in 7:
		var p := Vector3((i-3)*.188,2.036,-.249)
		var tint := PAPER if i%2 else tomato
		k.box(p,Vector3(.188,.052,.643),tint,Vector3(.175,0,0))
		k.tube(p+Vector3(-.09,-.056,.312),p+Vector3(.09,-.056,.312),.077,.077,tint,6)
	k.box(Vector3(0,2.162,-.43),Vector3(1.282,.136,.163),COPPER)
	# Bowl-and-steam enamel sign, parallel to the silhouette seen from town.
	var sign := Signs.BOWL
	k.tube(sign-OUT*.081,sign,Signs.RADIUS,Signs.RADIUS,NIGHT,16)
	k.patch(sign+OUT*.016, EAST*.194,Y*.024,GOLD)
	k.lit.quad(sign-EAST*.156+OUT*.024,sign+EAST*.156+OUT*.024,sign+EAST*.083-Y*.134+OUT*.024,sign-EAST*.083-Y*.134+OUT*.024,ROSE)
	for i in 3:
		var p := sign+Y*.057+EAST*(i-1)*.078+OUT*.033
		k.lit.tube([p,p+Y*.051+EAST*.017,p+Y*.115-EAST*.013],[.011],GOLD,5)

func _cook(k: Kit) -> void:
	# A little kettle with a porcelain toque, articulated through its whole
	# transform rather than adding a skeleton and a mesh to every whisk.
	k.timber.loft([[-.26,.062,.055,0,0],[-.18,.174,.162,0,0],[.051,.245,.223,0,0],[.197,.204,.201,0,0]],GOLD,12)
	k.pot(Z*.104,Vector3(.233,.167,.157),NIGHT,12)
	for side: float in [-1,1]:
		k.neon(Vector3(side*.075,.009,.254),Vector3(side*.074,.069,.254),.023,JADE)
		k.tube(X*side*.1-Y*.094,X*side*.26-Y*.225,.043,.041,COPPER,7)
		k.pot(X*side*.26-Y*.226,Vector3.ONE*.065,PAPER,6)
		k.pot(Vector3(side*.109,.293,0),Vector3(.132,.115,.135),PAPER,8)
	k.tube(Y*.159,Y*.26,.19,.183,PAPER)
	k.pot(Y*.32,Vector3(.116,.117,.142),PAPER,8)
	k.neon(-Y*.243,-Y*.274,.083,ICE)
