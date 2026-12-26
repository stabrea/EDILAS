extends Node3D
## The high concourse. All architecture is drawn in metres against the
## campaign's walkable cells. Passengers and the glidecar share the campaign clock.
const Transit=preload("res://world/transit.gd")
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
var _borough := preload("res://pilgrimage3d/district_horizon.gd").new(false)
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
var _station_lights:Array[OmniLight3D]=[]
var _pulse: Node3D
var _rail: Node3D

func _init() -> void:
	var streets:=_place("Below",_city,false)
	streets.get_node("Lights").material_override=_borough.paint
	_place("Concourse",_plaza)
	_borough.sightline(_place("Viaduct",_track,false))
	_place("Laboratory",_laboratory).position = LAB
	_place("NightKitchen",_kiosk).position = SHOP
	_place("Exchange",_exchange).position = STOP
	_train = _place("Tram",_tram,false)
	# The moving doors share the carriage transform. Their one-unit model
	# opens to adult height with its sill at the top landing.
	_train.scale.y=1.76
	add_child(_commute)
	_commute.mount(_train)
	_borough.sightline(_train)
	# The carriage sill is higher than the concourse. Keep all walking
	# surfaces intact, cutting only parts above that height toward the eye.
	for cut in _borough.cuts:cut.set_shader_parameter("floor_top",Transit.DECK+.046)
	for leaf:MeshInstance3D in _commute.door:
		leaf.material_override=_train.get_node("Structure").material_override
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
	for side:float in [-1.,1.]:
		var light:=OmniLight3D.new()
		light.position=Vector3(side*2.25,2.91,-4.38)
		light.light_color=Color("72d8e8") if side<0. else Color("ffbb83")
		light.omni_range=5.2
		light.omni_attenuation=1.44
		add_child(light)
		_station_lights.append(light)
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
	if s.flags.has(Transit.CAB):_train.position.x=Transit.train_x(s)
	var dusk:=1.0-smoothstep(-.18,.48,sin((s.minute+s.clock-360.0)*PI/720.0))
	_borough.update(t,dusk,s.pos)
	for lamp in _station_lights:lamp.light_energy=lerpf(.67,2.21,dusk)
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
	_train.position = Vector3(.81+signf(phase)*run*run*.85,1.42,-5.86)
	for i: int in _taxis.size():
		var cab := _taxis[i]
		var pos := fposmod(t*(2.94+i*.54)+23.0+i*11.9,44.0)-22.0
		var bob := sin(t*2.8+i)*.075
		match i:
			0:
				cab.position = Vector3(pos,-1.3+bob,6.02)
			1:
				cab.position = Vector3(-7.86,4.37+bob,-pos)
				cab.rotation.y = PI*.5
			2:
				cab.position = Vector3(8.55,4.40+bob,pos)
				cab.rotation.y = -PI*.5
			3:
				cab.position = Vector3(-pos,5.56+bob,-8.14)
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
			k.box(border-Y*.091,axis*length+Y*.17+sideward*.18,STEEL)
			k.box(border-Y*.34+sideward*.17*side,axis*length+Y*.46+sideward*.13,SLATE)
			k.glow(border-Y*.31+sideward*.245*side,axis*length+Y*.047+sideward*.028,ICE)
			# Break both rails and the posts for the full pedestrian route.
			# The smaller northern opening aligns with the moving tram doors.
			var gap:=Vector2(-.50,2.50) if flip else (Vector2(-5.62,3.62) if side<0 else Vector2(-1.5,1.5))
			var spans:=[Vector2(-length*.5,gap.x),Vector2(gap.y,length*.5)]
			if not flip and side<0:
				spans.append(Vector2(-4.38,-1.62))
				spans.append(Vector2(-.38,2.38))
			for i in range(-4 if flip else -6,5 if flip else 7):
				if i>gap.x and i<gap.y:continue
				var p:=border+axis*i
				k.box(p+Y*.411,Vector3(.108,.822,.108),NIGHT)
				k.glow(p+Y*.82,Vector3(.14,.043,.14),GOLD if i%3==0 else ICE)
				k.box(p-Y*.52+sideward*side*.11,Vector3(.21,.71,.21),NIGHT)
			for pair:Vector2 in spans:
				var support:=border+axis*(pair.x+pair.y)*.5
				var span:=axis*(pair.y-pair.x)
				k.box(support+Y*.78,span+Y*.064+sideward*.073,COPPER)
				k.glow(support+Y*.42,span+Y*.021+sideward*.024,ICE.darkened(.20))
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
	var stem := Vector3(-6.83,0,-1.23)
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

func _city(k: Kit) -> void:
	_borough.build(k.lit)

func _track(k: Kit) -> void:
	# Three level station sills share the same offsets as the door collider.
	for station:String in Transit.STOPS:
		var x:float=Transit.STOPS[station]
		var tint:=ICE if x==-1. else JADE if x<0. else ROSE
		for step in 9:
			var front:=Transit.BOTTOM-step*.2
			var y:=Transit.DECK*(step+1.)/9.
			var edge:=Vector3(x,y,front)
			k.quad(edge-X*.6,edge+X*.6,edge+X*.6-Z*.2,edge-X*.6-Z*.2,SLATE)
			k.quad(edge-X*.6,edge+X*.6,edge+X*.6-Y*.18,edge-X*.6-Y*.18,NIGHT)
			k.patch(edge-Y*.022+Z*.004,X*.56,Y*.012,tint if step==8 else GOLD)
		var top:=Vector3(x,Transit.DECK,Transit.LANDING)
		k.panel(x,Transit.LANDING-.064,1.2,.13,Transit.DECK,SLATE)
		var base:=Vector3(x,0.,Transit.BOTTOM)
		for side:float in [-1.,1.]:
			var u:=base+X*side*.6
			var v:=top+X*side*.6
			k.quad(u,v,v-Y*Transit.DECK,u-Y*.13,NIGHT)
			k.quad(u+Y*.86,v+Y*.86,v+Y*.9,u+Y*.9,COPPER)
			k.patch(u+Y*.44,X*.022,Y*.44,tint)
			k.patch(v+Y*.44,X*.022,Y*.44,tint)
	var start := Vector3(0,1.09,-5.86)
	k.box(start,Vector3(88,.37,1.65),NIGHT)
	for side: float in [-1,1]:
		var lip := start+Z*(.805*side)
		k.box(lip,Vector3(88,.25,.086),STEEL)
		k.glow(lip+Z*.053,Vector3(88,.052,.034),ICE)
		k.box(start+Y*.245+Z*(side*.44),Vector3(88,.14,.14),SLATE)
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
		var p := Vector3(2.25*side,0,-4.79)
		k.box(p+Y*2.15,Vector3(.25,4.48,.223),NIGHT)
		k.glow(p+Y*2.27+Z*.12,Vector3(.069,3.70,.031),ICE)
		k.box(p+Y*4.38,Vector3(.41,.32,.34),COPPER)
		k.box(p+Y*4.33-Z*1.05,Vector3(.14,.15,2.14),COPPER)
		k.box(p+Y*4.03-Z*.19,Vector3(.13,.78,.17),STEEL,Vector3(-.42,0,0))
	k.box(Vector3(0,4.48,-4.79),Vector3(4.73,.228,.171),NIGHT)
	k.glow(Vector3(0,4.50,-4.687),Vector3(4.6,.046,.03),GOLD)
	var emblem := Vector3(0,4.366,-4.62)
	k.box(emblem,Vector3(.727,.727,.085),SLATE,Vector3(0,0,PI*.25))
	k.patch(emblem+Z*.048,(X+Y)*.21,(Y-X)*.21,GOLD)
	k.patch(emblem+Z*.055,(X+Y)*.166,(Y-X)*.166,NIGHT)
	k.patch(emblem+Z*.061,(X*.84+Y)*.071,(Y-X*.84)*.071,ICE)
	k.glint(emblem+Z*.075,ICE,.48)

	# Ribbed barrel vault. The two flanks are opaque and the crown is
	# an open skylight, keeping the track legible from the opposite side.
	for i in 12:
		var a:=PI*i/12.
		var b:=PI*(i+1)/12.
		var u:=Vector3(0,4.28+.85*sin(a),-5.9+1.53*cos(a))
		var v:=Vector3(0,4.28+.85*sin(b),-5.9+1.53*cos(b))
		if i<4 or i>=8:
			k.quad(u-X*4.16,v-X*4.16,v+X*4.16,u+X*4.16,SLATE if i%2 else NIGHT)
		for x:float in [-4.13,-2.25,0.,2.25,4.13]:
			k.quad(u+X*x,v+X*x,v+X*x-Y*.116,u+X*x-Y*.116,COPPER)
			k.quad(u+X*(x-.047),v+X*(x-.047),v+X*(x+.047),u+X*(x+.047),STEEL)
	for s:float in [-1.,1.]:
		k.box(Vector3(0,4.24,-5.9+1.535*s),Vector3(8.42,.14,.09),NIGHT)
		k.glow(Vector3(0,4.164,-5.9+1.535*s),Vector3(8.29,.028,.07),PAPER)

func _tram(k: Kit) -> void:
	# All local heights below are in the car frame (1.76 m per vertical unit).
	# A clear aisle runs above the deck at y=.11. The pane openings pass
	# through both skins, exposing the seat backs and the skyline behind.
	var paint:=Color("b33348")
	var velvet:=Color("9f3045")
	var lining:=Color("d6ac78")
	for car in 2:
		var o:=X*(float(car)-.5)*3.62
		k.box(o+Vector3(0,.055,-.2865),Vector3(3.42,.11,1.787),NIGHT)
		k.panel(o.x,-.285,3.34,1.699,.111,Color("845743"))
		for i in 7:
			k.panel(o.x,-.78+.191*i,3.34,.006,.112,Color("432c2b"))
		k.box(o+Vector3(0,1.252,-.286),Vector3(3.44,.064,1.603),STEEL)
		k.box(o+Vector3(0,1.298,-.286),Vector3(2.52,.044,.99),SLATE)
		# Back wall, upholstered rail seat, recessed plinth and five stitched divisions.
		k.box(o+Vector3(0,.366,-1.147),Vector3(3.4,.512,.066),paint)
		_tram_post(k,o+Vector3(0,.214,-.941),Vector3(2.97,.204,.318),SLATE)
		k.box(o+Vector3(0,.342,-.897),Vector3(3.13,.076,.43),velvet)
		k.box(o+Vector3(0,.482,-1.047),Vector3(3.13,.277,.088),PLUM,Vector3(-.141,0,0))
		k.patch(o+Vector3(0,.325,-.681),X*1.555,Y*.006,COPPER)
		for i in 5:
			var row:=o+X*.52*(i-2)
			k.panel(row.x,-.849,.009,.336,.381,Color("53192e"))
			k.patch(row+Vector3(0,.491,-.999),X*.005,(Y-Z*.141)*.111,Color("592d51"))
			k.patch(row+Vector3(0,.464,-.992),X*.012,Y*.007,COPPER)
		k.patch(o+Vector3(0,.336,-1.181),X*1.702,Y*.023,GOLD)
		# A continuous ceiling lamp with separate bead trim and a grab rail.
		k.patch(o+Vector3(0,1.219,-.455),X*1.407,Z*.088,PAPER)
		k.patch(o+Vector3(0,1.218,-.455),X*1.39,Z*.046,Color("fffbed"))
		k.box(o+Vector3(0,1.175,.311),Vector3(3.35,.022,.039),COPPER)
		for x:float in [-1.32,-.813,.813,1.32]:
			var peg:=o+Vector3(x,1.165,.31)
			# Split loops stay clear of the doorway and standing headroom.
			for grip:float in [-1.,1.]:
				var corner:=peg+X*.055*grip-Y*.098
				k.quad(peg,peg+X*.019*grip,corner+X*.022*grip,corner,Color("864123"))
			k.patch(peg-Y*.098,X*.076,Y*.011,GOLD)
		for side:float in [-1.,1.]:
			# The sliding leaves are assembled separately in the shared train frame.
			var sidewall:=o+Vector3(1.144*side,.33,.57)
			k.box(sidewall,Vector3(1.107,.44,.073),paint)
			k.patch(sidewall+Vector3(0,.006,.038),X*.552,Y*.023,GOLD)
			k.patch(sidewall+Vector3(0,.199,.038),X*.552,Y*.01,PAPER)
			k.patch(sidewall+Vector3(0,-.174,.038),X*.552,Y*.008,COPPER)
			# A brass diamond identifies the line even as the carriage turns away.
			var seal:=sidewall+Vector3(.238*side,.006,.04)
			for r:float in [1.,.71,.36]:
				k.patch(seal-Z*r*.001,(X*.117+Y*.067)*r,(X*.117-Y*.067)*r,PAPER if r==1. else NIGHT if r>.5 else ICE)
			k.box(o+Vector3(side*1.06,-.011,0),Vector3(.734,.118,1.10),SLATE)
			_tram_post(k,o+Vector3(.622*side,.677,.536),Vector3(.062,1.134,.142),NIGHT)
			k.patch(o+Vector3(.622*side,.677,.609),X*.016,Y*.56,GOLD)
			# Tall observation panes share the solid corner frames.
			for wall:float in [.573,-1.145]:
				_tram_post(k,o+Vector3(1.662*side,.867,wall),Vector3(.086,.719,.066),lining)
			_tram_post(k,o+Vector3(.546*side,.882,-1.145),Vector3(.044,.655,.062),COPPER)
			# The driver ends face along the track. Low waist panels leave
			# standing passengers a sightline both ways down the viaduct.
			var end:=o+Vector3(side*1.679,.33,-.286)
			k.box(end,Vector3(.062,.44,1.708),paint)
			k.patch(end+X*side*.033,Z*.848,Y*.024,GOLD)
			for lamp:float in [-1.,1.]:
				var light:=end+Vector3(side*.032,.106,lamp*.626)
				k.patch(light,Z*.114,Y*.059,NIGHT)
				k.patch(light+X*.003*side,Z*.086,Y*.037,ICE if side>0 else ROSE)
			# Birch headliner with a tapered steel roof return.
			var eave:=o+Vector3(0,1.184,-.286+side*.894)
			var lip:=eave+Y*.099-Z*side*.094
			k.quad(eave-X*1.711,eave+X*1.711,lip+X*1.711,lip-X*1.711,lining)
			k.patch(eave-Z*.028*side+Y*.031,X*1.696,(Y-Z*.95*side)*.009,PAPER)
			k.box(o+Vector3(side*1.674,1.188,-.286),Vector3(.074,.069,1.723),SLATE)
			# Ribs on the rooftop cooler catch the station lights.
			for i in 3:k.panel(o.x+side*(.78+i*.145),-.286,.057,.66,1.322,NIGHT)
		if car==0:
			k.patch(o+Vector3(0,.114,.547),X*.583,Z*.05,GOLD)
			for i in 6:
				k.panel(o.x+(i-2.5)*.175,.545,.088,.086,.116,NIGHT)
		else:
			# The second coach is a through-service, with a fixed observation bay.
			k.box(o+Vector3(0,.33,.57),Vector3(1.18,.44,.073),paint)
			k.patch(o+Vector3(0,.336,.608),X*.59,Y*.023,GOLD)
			k.patch(o+Vector3(0,.529,.608),X*.59,Y*.01,PAPER)
	# Coupler and accordion joint sit below the side windows.
	k.box(Vector3(0,.36,-.287),Vector3(.234,.70,1.27),NIGHT)

# Both ends of a post meet solid furniture or a roof. Leave the two
# embedded caps out of the batch to pay for the hardware on the coach.
func _tram_post(k:Kit, at:Vector3, span:Vector3, tint:Color)->void:
	var y:=Y*span.y*.5
	for axis:int in [0,2]:
		var across:=Z*span.z*.5 if axis==0 else X*span.x*.5
		var half:=X*span.x*.5 if axis==0 else Z*span.z*.5
		for side:float in [-1.,1.]:
			var mid:=at+half*side
			var edge:=across*(side if axis==0 else -side)
			k.quad(mid-y-edge,mid+y-edge,mid+y+edge,mid-y+edge,tint)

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
