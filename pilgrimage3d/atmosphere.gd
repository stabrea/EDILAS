extends Node3D
## One depth-tested, unlit batch. The only clocks are the saved world time
## and the fishing controller's cast time, so pausing freezes ambient motion.
const State = preload("res://core/state.gd")
const Nodes = preload("res://journey/nodes.gd")
const Angling = preload("res://view/angling.gd")
const Fishing = preload("res://journey/fishing.gd")
const Swimming = preload("res://journey/swimming.gd")
const WetPath = preload("res://pilgrimage3d/wet_path.gd")
const Hero = preload("res://pilgrimage3d/hero.gd")
const WATER := -0.043
const CATCH_SIZE := .79
const FOAM := Color("#befaf1")
const SURFACE := Color("#0a3041")
const RAYS := {"trout":Color("#e96e41"),"pike":Color("#c9a452"),"lantern":Color("#ffa530"),
	"glass":Color("#62ddd6"),"sun":Color("#ffca3e")}
const INK := Color("#172730")
const UP := Vector3.UP
const CURRENT := [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]

var wet_path := WetPath.new()
var _batch := ImmediateMesh.new()
var _material := StandardMaterial3D.new()
var _open := false
var _camera := Basis.IDENTITY
var _center := Vector2i.MAX
var _spots: Array[Vector2i] = []
var _runs: Array[Vector2i] = []
var _plants: Array[Vector2i] = []
var _grove: Array[Vector2i] = []
var _lanes: Array[Vector2i] = []
var _flight_origin := Vector2.ZERO
var _flight_id := -1
var _source := 0
var _seed := -1
var _last := -1
var panes := PackedVector3Array()

func _init() -> void:
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var host := MeshInstance3D.new()
	host.mesh = _batch
	host.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.name = "WeatherAndWater"
	add_child(host)

func sync(s: State, rod: RefCounted, reduced: bool, camera: Camera3D, world: RefCounted = null, hero: Node3D = null) -> void:
	# Sample the actual landing before the 24 Hz weather throttle.
	if hero: wet_path.sample(s,hero,world,reduced)
	var pole := rod as Angling
	var fishing := pole != null and (pole.active or pole.landing > 0.0)
	var t := 0.0 if reduced else s.elapsed
	var key := hash([s.get_instance_id(),s.mode,s.place,s.weather,s.day,s.minute,s.region,
		floori(t*24.0),wet_path.revision,camera.size,reduced,s.depleted.size(),s.blocks.size(),
		Vector2i(s.pos.round()) if reduced else Vector2i.ZERO])
	if not fishing and key == _last:
		return
	_last = -1 if fishing else key
	_camera = camera.global_basis
	_batch.clear_surfaces()
	_open = false
	if s.mode == "field":
		_school(s,t,world,pole,fishing,reduced)
		if fishing:
			_cast(s,pole,reduced,hero)
		if not reduced:
			if hero: wet_path.draw(self,t)
			_wake(s,t)
			if world:
				_chimneys(s,world,t)
			if s.weather in ["rain","snow","storm","drizzle"]:
				_storm(s,t)
			else:
				_seasons(s,t)
				if s.weather == "clear" and s.minute > 350 and s.minute < 1090:
					_flock(s,t,world)
	else:
		_center = Vector2i.MAX
		_flight_id = -1
		_spots.clear()
		_runs.clear()
		_plants.clear()
		_grove.clear()
		_lanes.clear()
	if s.mode=="room" and s.place=="tavern" and not reduced:
		_hot_supper(t)
	if s.mode=="room" and not panes.is_empty():
		_window_light(s,t,reduced)
	if s.mode=="room" and s.place=="rainmarket" and not reduced:
		if s.weather in ["rain","storm","snow","drizzle"]:_storm(s,t)
	elif not reduced and (s.mode != "field" or s.weather not in ["rain","storm","snow","drizzle"]):
		_motes(s,t)
	if _open:
		_batch.surface_end()

func _tri(a: Vector3,b: Vector3,c: Vector3,ink: Color) -> void:
	if not _open:
		_batch.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_material)
		_open = true
	_batch.surface_set_color(ink)
	_batch.surface_add_vertex(a)
	_batch.surface_add_vertex(b)
	_batch.surface_add_vertex(c)

# The window frames supply the actual room-space apertures. A soft shaft
# and the six projected panes share the weather batch and depth test.
func _window_light(s: State, t: float, still: bool) -> void:
	var angle := (s.minute-360.0)/720.0*PI
	var height := sin(angle)
	var day := smoothstep(-0.18,0.36,height)
	var beam := Color("#87baff").lerp(Color("#ffce80").lerp(Color("#ffebba"),maxf(height,0.0)),day)
	var power := lerpf(0.35,1.0,day)*(1.0 if s.weather=="clear" else 0.26)
	for i: int in range(0,panes.size(),2):
		var glass := panes[i]
		var inside := panes[i+1]
		var cross := UP.cross(inside)
		var direction := inside+cross*0.35*cos(angle)
		var slope := lerpf(1.88,0.83,absf(height))
		var ground := Vector3(glass.x,0.022,glass.z)+direction*slope*glass.y
		var tint := Color(beam,power*0.17)
		for x: int in [-1,1]:
			for y: int in [-1,0,1]:
				var mid := ground+cross*(x*0.174)+direction*(y*0.326*slope)
				var a := cross*0.149
				var b := direction*(0.14*slope)
				_tri(mid-a-b,mid+a-b,mid+a+b,tint)
				_tri(mid-a-b,mid+a+b,mid-a+b,tint)
		for x: int in [-1,1]:
			var a := glass+cross*(x*0.17)-UP*0.08
			var b := ground+cross*(x*0.17)
			var side := cross*0.152
			for v: Vector3 in [a-side,a+side,b+side,a-side,b+side,b-side]:
				_batch.surface_set_color(Color(beam,power*0.16*clampf(v.y/1.45,0.0,1.0)))
				_batch.surface_add_vertex(v)
		if not still:
			for m: int in 7:
				var phase := t*0.52+float(m*23+i*37)
				var motep := glass.lerp(ground,0.23+0.067*m+0.098*cos(phase))
				motep += cross*0.29*sin(phase*0.64)+UP*0.14*cos(phase*0.45)
				_glint(motep,0.014,0.019,Color(beam,power*(0.47+0.28*sin(phase*2))))

func _ribbon(a: Vector3,b: Vector3,width: float,ink: Color) -> void:
	var cross := (b-a).cross(_camera.z).normalized()*width*0.5
	_tri(a-cross,a+cross,b+cross,ink)
	_tri(a-cross,b+cross,b-cross,ink)

func _glint(p: Vector3,rx: float,ry: float,ink: Color) -> void:
	var across := _camera.x * rx
	var high := _camera.y * ry
	_tri(p+high,p+across,p-high,ink)
	_tri(p+high,p-high,p-across,ink)

func _arc(p: Vector3,radius: float,begin: float,span: float,ink: Color,count: int) -> void:
	var previous := p+Vector3(cos(begin),0,sin(begin))*radius
	for i: int in range(1,count+1):
		var angle := begin + span*float(i)/count
		var next := p+Vector3(cos(angle),0,sin(angle))*radius
		_ribbon(previous,next,0.019,ink)
		previous = next

static func _at(p: Vector2, elevation: float) -> Vector3:
	return Vector3(p.x,elevation,p.y)

func _school(s: State, t: float, world: RefCounted, rod: Angling, fishing: bool, quiet: bool) -> void:
	var center := Vector2i(s.pos.round())
	if _seed != s.seed_value or _source != s.get_instance_id() or _center == Vector2i.MAX or center.distance_squared_to(_center) > 9:
		_spots.clear()
		_runs.clear()
		_plants.clear()
		_grove.clear()
		_lanes.clear()
		_seed = s.seed_value
		_source = s.get_instance_id()
		_center = center
		# Cache the swim lanes with the local terrain. Never cross diagonals,
		# where the bank can cut across a fish even if both ends are wet.
		for y: int in range(center.y-13,center.y+14):
			for x: int in range(center.x-13,center.x+14):
				var p := Vector2i(x,y)
				var tile: Dictionary = world.tile(p) if world else s.tile(p)
				if tile.get("object","") == "fish" and tile.get("ground","")=="water":
					_spots.append(p)
					_runs.append(_lane(s,p,world))
				elif tile.get("object","") in ["bush","herb"]:
					_plants.append(p)
				elif tile.get("object","")=="tree":
					_grove.append(p)
				elif WetPath.surface(tile) in ["road","grass"] and WetPath.basin(p).y>0.0:
					_lanes.append(p)
	for i: int in _spots.size():
		var p := _spots[i]
		if (fishing and rod.pool == p and (rod.species!="" or rod.landing>0)) or Nodes.depleted(s,p) or s.blocks.has(p):
			continue
		var distance := Vector2(p).distance_squared_to(s.pos)
		if distance > 121.0:
			continue
		var run := _runs[i]
		var wide := run!=Vector2i.ZERO and not s.blocks.has(p+run)
		var axis := _at(run,0) if wide else Vector3.RIGHT
		var side := axis.cross(UP)
		var seed_phase := posmod(hash(p),271)*0.26
		var clock := t*(0.87 if wide else 1.3)+seed_phase+0.23*sin(t*1.4+seed_phase)
		var radius := 0.44 if wide else 0.106
		var pos := _at(p,WATER)+axis*((0.45 if wide else 0.0)+cos(clock)*radius)+side*sin(clock)*0.106
		var dir := (side*cos(clock)*0.106-axis*sin(clock)*radius).normalized()
		var species := Fishing._species(s,p,(hash(p)&1)==1)
		_fish(pos,dir,0.76 if wide else 0.71,t*7.1+seed_phase,species,false,distance<42.0)
		if quiet:
			continue
		var phase := fposmod(clock*0.8,1.0)
		_arc(_at(p,WATER+0.005),0.15+phase*0.29,clock,TAU*0.82,Color(FOAM,0.74*sin(PI*phase)),13)

static func _lane(s: State, p: Vector2i, world: RefCounted) -> Vector2i:
	for i: int in 4:
		var run: Vector2i = CURRENT[(hash(p)+i)&3]
		var tile: Dictionary = world.tile(p+run) if world else s.tile(p+run)
		if tile.get("ground","")=="water" and tile.get("object","")=="":
			return run
	return Vector2i.ZERO

# Keep the keel below the opaque surface. Only water tint and occlusion
# change as the same fish clears the stream.
func _fish(p: Vector3, forward: Vector3, size: float, wave: float, species: String, landed: bool, close: bool) -> void:
	var flank := forward.cross(UP).normalized()
	if flank.is_zero_approx():flank=Vector3.RIGHT
	var high := flank.cross(forward).normalized()
	if landed:
		p -= forward*0.31*size
	var length := forward*size
	var width := flank*size
	# Keep the anatomical axis continuous as the head swings past the lens.
	# Camera order only affects the surfaces, never the phase of the tail.
	var near_side := width if flank.dot(_camera.z)>=0.0 else -width
	var depth := high*size
	var tall := 0.69 if species=="pike" else (1.24 if species in ["sun","lantern"] else 1.0)
	var scales: Color = Angling.SCALES.get(species,FOAM)
	var fins: Color = RAYS.get(species,FOAM)
	if not landed:
		scales = SURFACE.lerp(scales,0.67 if species in ["lantern","sun"] else 0.55)
		fins = SURFACE.lerp(fins,0.72)
	var back := scales.darkened(0.35)
	var belly := scales.lerp(Color("#fff0c9") if landed else FOAM,0.75 if landed else 0.39)
	var lip := p+length*0.31
	var gill := p+length*0.135
	var mid := p+width*sin(wave+1.4)*0.01
	var hip := p-length*0.147+width*sin(wave+0.58)*0.042
	var root := p-length*0.256+width*sin(wave)*0.077
	var bend := width*(0.14*sin(wave-0.68))
	if landed:
		bend += high*size*0.055*sin(wave)
	var notch := p-length*0.365+bend*0.74
	var fork := p-length*0.442+bend
	var ray := (depth if landed else width*0.67+depth*0.60)*(0.112 if species!="lantern" else 0.148)
	for sign_y: float in [-1.0,1.0]:
		var lobe := fork+ray*sign_y
		_tri(root,lobe,notch,fins)
		_tri(root,root+ray*sign_y*0.42,lobe,fins.lightened(0.14))
		if landed:
			_ribbon(root,lobe,0.016,back)
			_ribbon(root,lobe.lerp(notch,0.39),0.011,belly)
	if not close:
		for f: Vector3 in [width,-width]:
			_tri(lip,mid+f*0.095,mid,back)
			_tri(mid,mid+f*0.095,root,scales)
		return
	# Four tapered cross sections and a traveling bend, with a narrow tail
	# stock and independent pectoral strokes. Draw the near side last.
	var heights := depth*tall
	for f: Vector3 in [-near_side,near_side]:
		var cheek := gill+f*0.083
		var side := mid+f*0.096
		var peduncle := hip+f*0.056
		var jaw := gill-heights*0.078
		var brow := gill+heights*0.088
		var ridge := mid+heights*0.115
		var keel := mid-heights*0.098
		var saddle := hip+heights*0.068
		var vent := hip-heights*0.050
		_tri(lip,cheek,brow,scales)
		_tri(lip,jaw,cheek,belly)
		_tri(cheek,jaw,keel,belly)
		_tri(cheek,keel,side,scales.lightened(0.21))
		_tri(brow,cheek,ridge,back)
		_tri(cheek,side,ridge,scales)
		_tri(side,keel,vent,belly)
		_tri(side,vent,peduncle,scales.lightened(0.15))
		_tri(ridge,side,saddle,back)
		_tri(side,peduncle,saddle,scales)
		_tri(root,saddle,peduncle,back)
		_tri(root,peduncle,vent,scales)
		var sweep := 0.158+0.031*sin(wave*0.7)
		var tip := mid+f*sweep-heights*0.070-length*0.038
		_tri(cheek,side-heights*0.02,tip,fins)
		_tri(cheek,tip,tip+length*0.064,fins.lightened(0.17))
		if landed and f==near_side:
			_ribbon(brow,cheek,0.015,back)
			_ribbon(cheek,jaw,0.011,fins)
			_ribbon(lip,lip.lerp(cheek,0.39)-heights*0.025,0.012,INK)
		var eye := lip.lerp(cheek,0.52)+heights*0.022
		_glint(eye,0.029*size,0.029*size,belly)
		_glint(eye,0.019*size,0.020*size,INK)
		if landed:
			_glint(eye+_camera.y*0.008,0.009,0.009,Color.WHITE)
	var crown := mid+heights*0.115
	var crest := crown-length*0.07+heights*(0.108 if species=="sun" else 0.066)
	_tri(crown,crest,hip+heights*0.060,fins)
	_tri(crest,hip+heights*0.114,hip+heights*0.060,fins.darkened(0.26))
	var sheen := 0.52+0.20*cos(wave*0.34)
	_ribbon(gill+near_side*0.082,mid+near_side*0.097,0.020,Color(belly,sheen))
	_ribbon(mid+near_side*0.097,hip+near_side*0.056,0.016,Color(belly,sheen))
	for j: int in (5 if landed else 3):
		var u := (j+0.5)/(5.0 if landed else 3.0)
		var spot := gill.lerp(hip,u)+near_side*0.055+heights*(0.025+0.026*(j%2))
		var radius := size*(0.032 if species=="lantern" else 0.015)
		_glint(spot,radius,radius*0.86,Color("#fff5cb") if species!="trout" else INK)

func _wake(s: State,t: float) -> void:
	if not Swimming.active(s):
		return
	var forward := s.facing.normalized()
	var moving := bool(s.battle.get("moving",false))
	for i in 2:
		var age := fposmod(t*(1.65 if moving else 0.67)+i*0.5,1.0)
		var p := _at(s.pos-forward*age*(0.72 if moving else 0.09), WATER+0.006)
		var radius := 0.31+0.42*age
		var ink := Color(FOAM,sin(PI*age)*(0.86 if moving else 0.49))
		_arc(p,radius,forward.angle()-1.5,3.0,ink,13)
		_arc(p,radius,forward.angle()+1.9,2.4,ink,9)

func _cast(s: State, rod: Angling, quiet: bool, hero: Node3D = null) -> void:
	var pool := Vector2(rod.pool)
	var dir := _at(s.pos.direction_to(pool),0.0)
	if dir.is_zero_approx():
		dir = Vector3.FORWARD
	var side := dir.cross(UP)
	var hand := _at(s.pos,1.04)+dir*0.32+side*0.145
	if hero is Hero and not hero._hands.is_empty():
		hand=to_local(hero._hands[0].global_transform*Hero.Food.GRIP)
	var lift := clampf(1.0-rod.landing/1.2,0.0,1.0) if rod.landing > 0 else 0.0
	var cast := smoothstep(0,0.52,rod.age) if rod._casting and not quiet and rod.landing<=0 else 1.0
	var tug := (1.0-smoothstep(0,0.42,rod.age)) if rod._turn>1 and not quiet and rod.landing<=0 else 0.0
	var angle := lerpf(-0.55,0.80,cast)-tug*0.28-(1.0 if quiet and rod.landing>0.0 else lift)*0.42
	var tension := float(rod.tension)/8.0
	var previous := hand
	for i: int in range(1,9):
		var u := i/8.0
		var bent := angle+u*u*(0.42*tension+0.24*tug)
		var next := previous + (dir*sin(bent) + UP*cos(bent))*0.21
		_ribbon(previous,next,lerpf(0.063,0.027,u),Color("#684032") if i <= 2 else Color("#dab578"))
		if i%2==0:
			_ribbon(next.lerp(previous,0.12),next,0.056,Color("#ffe8a3"))
		previous = next
	var tip := previous
	_glint(hand-dir*0.07,0.075,0.085,Color("#c78e46"))
	if rod.species=="" and rod.landing <= 0:
		return
	var age := 0.0 if quiet else rod.age
	var pivot := _at(pool,WATER)+dir*(-0.13 if rod.species=="trout" else 0.13)
	var float_pos := pivot+side*sin(3.0*age)*0.12+UP*cos(5.2*age)*0.026
	var bob := tip.lerp(float_pos,cast)+UP*0.95*sin(PI*cast)-dir*tug*0.24
	var aim := (-dir if rod.species=="trout" else dir).rotated(UP,0.32*sin(age*3.0))
	if rod.landing > 0.0:
		# Lift beside the tip, over the water. Keep the first arc low enough
		# that a companion on the bank remains readable at phone scale.
		var raised := hand+dir*0.58+UP*0.57+side*0.31
		bob = raised if quiet else float_pos.lerp(raised,smoothstep(0.0,0.88,lift))+(UP*0.67+side*0.27)*sin(PI*lift)
	var bite := rod._casting and age>0.52 and age<1.07 and rod.landing<=0
	if bite:
		bob.y -= 0.09*sin(PI*(age-0.52)/0.55)
	var line := tip
	for i: int in range(1,10):
		var u := i/9.0
		var next := tip.lerp(bob,u)-UP*sin(u*PI)*(1.0-tension)*0.19
		_ribbon(line,next,0.016,Color("#fff2c9"))
		line = next
	if rod.landing > 0.0:
		# The mouth stays on the line as the fish breaks the surface, kicks
		# and comes to rest hanging clear of the pilgrim's arm.
		var beat := 0.0 if quiet else lift*21.0
		var tilt := 0.92 if quiet else smoothstep(0.,.45,lift)*(.64+.34*lift+sin(beat)*.22*(1.-lift))
		var suspended := aim*cos(tilt)+UP*sin(tilt)
		_fish(bob,suspended,CATCH_SIZE,beat,rod.species,true,true)
		if not quiet and lift<0.55:
			var rise := lift/0.55
			_arc(pivot,0.18+rise*0.34,0.0,TAU,Color(FOAM,1.0-rise),15)
			for drop: int in 7:
				var splash := _at(Vector2.from_angle(drop*TAU/7),0.0)*rise*0.52
				_glint(pivot+splash+UP*sin(PI*rise)*(0.39+0.14*(drop%3)),0.028,0.052,Color(FOAM,1.0-rise))
		return
	if cast >= 0.96:
		_fish(bob-aim*(.31*CATCH_SIZE),aim,CATCH_SIZE,age*8.0,rod.species,false,true)
	_glint(bob+UP*0.065,0.073,0.12,Color("#ef553d"))
	_glint(bob+UP*0.11,0.047,0.054,Color.WHITE)
	if cast >= 0.96:
		_arc(pivot,0.25+sin(age*4.0)*0.05,0.0,TAU,Color(FOAM,0.86),19)
		if bite:
			var splash := (age-0.52)/0.55
			for i: int in 7:
				var kick := Vector3(cos(i*TAU/7),0,sin(i*TAU/7))*splash*0.48
				_glint(pivot+kick+UP*sin(PI*splash)*0.47,0.028,0.068,FOAM)

func _seasons(s: State,t: float) -> void:
	var season := int((s.day-1)/7.0)%4
	if season==3 or s.region not in [0,1,3,6]: return
	var night := s.minute<360 or s.minute>=1080
	var afternoon := s.minute>=540 and s.minute<1020 and s.weather=="clear"
	var groups := 0
	if night or (afternoon and season!=2):
		for p: Vector2i in _plants:
			var d2 := Vector2(p).distance_squared_to(s.pos)
			if d2>68.0 or s.blocks.has(p) or Nodes.depleted(s,p): continue
			var phase := float(posmod(hash(p)^s.seed_value,151))*0.31
			var alpha := smoothstep(0.55,3.2,d2)*(1.0-smoothstep(40.0,68.0,d2))
			if alpha<=0.01: continue
			if night:
				_fireflies(_at(p,0.57),t,phase,alpha)
			else:
				_butterfly(_at(p,0.65),t,phase,alpha)
			groups+=1
			if groups>=6: break
	if season==1: return
	var leaves := 0
	for p: Vector2i in _grove:
		var d2 := Vector2(p).distance_squared_to(s.pos)
		if d2>78.0 or s.blocks.has(p) or Nodes.depleted(s,p): continue
		var phase := t*0.27+float(posmod(hash(p),247))*0.293
		var age := fposmod(phase,1.0)
		var center := _at(p,(1.0-age)*2.73+0.07)+Vector3(-age*1.66+cos(phase*14.0)*0.48,0,sin(phase*19.0)*0.35)
		var opacity := sin(PI*age)*(0.44 if night else 0.84)*smoothstep(0.9,4.0,d2)
		var hue := Color("#f2b6aa") if season==0 else Color("#e58136")
		var length := (0.046 if season==0 else 0.073)
		var axis := _camera.x.rotated(_camera.z,phase*16.0)*length
		var edge := axis.cross(_camera.z)*0.65
		_tri(center-axis,center+edge,center+axis,Color(hue,opacity))
		_tri(center-axis,center-edge,center+axis,Color(hue.darkened(0.18),opacity))
		leaves+=1
		if leaves>=9: break

func _butterfly(base: Vector3,t: float,phase: float,alpha: float) -> void:
	# Follow a loose figure eight, pausing to feed between beats.
	var arc := phase+t*1.45
	var hover := smoothstep(-0.8,0.35,sin(arc*0.56))
	var p := base+Vector3(sin(arc)*0.53,0.27*hover+sin(arc*3.4)*0.087,sin(2.0*arc)*0.36)
	var f := Vector3(0.53*cos(arc),0,0.72*cos(2.0*arc)).normalized()
	var span := f.cross(UP)
	var beat := 0.48+sin(phase+t*25.7)*(0.31+hover*0.36)
	var hue := Color("#7ff7ed") if sin(phase)>0.0 else Color("#ffbd53")
	for sign_x: float in [-1.0,1.0]:
		var wing := span*sign_x*cos(beat)+UP*sin(beat)
		var tip := p+wing*0.148+f*0.116
		var sweep := p+wing*0.124-f*0.047
		var tail := p+wing*0.068-f*0.096
		_tri(p,tip,sweep,Color(INK,alpha))
		_tri(p,tail,sweep,Color(hue.darkened(0.19),alpha))
		_tri(p+wing*0.022,tip.lerp(p,0.18)+_camera.z*0.004,sweep.lerp(p,0.13),Color(hue,alpha))
		_glint(tip.lerp(sweep,0.32),0.016,0.013,Color("#fff1ce",alpha))
	_ribbon(p-f*0.066,p+f*0.065,0.032,Color(INK,alpha))

func _fireflies(base: Vector3,t: float,phase: float,alpha: float) -> void:
	for i: int in 4:
		var sweep := phase+i*2.37+t*(0.64+i*0.11)
		var light := smoothstep(-0.5,0.93,sin(sweep*2.45))*alpha
		if light<0.05: continue
		var p := base+Vector3(sin(sweep)*0.87,0.16+sin(sweep*1.6)*0.42,cos(sweep*0.8)*0.85)
		_glint(p,0.14,0.14,Color("#c1e642",light*0.09))
		_glint(p,0.071,0.071,Color("#a8f052",light*0.29))
		_glint(p,0.030,0.036,Color("#f8ff9a",light))

func _storm(s: State,t: float) -> void:
	var snow := s.weather == "snow"
	var heavy := s.weather == "storm"
	var speed := 1.43 if snow else 14.5 if heavy else 11.0
	for i in (152 if heavy else 42 if s.weather=="drizzle" else 82):
		var u := t*speed*(0.86+0.048*(i%7))
		var y := fposmod(i*0.705-u,7.0)
		var x := fposmod(i*11.213+y*0.23-s.pos.x+12.0,24.0)-12.0
		var z := fposmod(i*7.874-s.pos.y+12.0,24.0)-12.0
		var p := _at(s.pos+Vector2(x,z),y)
		if preload("res://community/rain_shelter.gd").covered(s,p):continue
		var dim := 0.32 if x*x+z*z<2.1 else 1.0
		if snow:
			_glint(p+Vector3(sin(t+i),0,cos(t*1.8+i))*0.31,0.026,0.032,Color("#ecfbff",0.85*dim))
		else:
			var end := p+Vector3(0.085,0.36,0.0)*(1.0 if heavy else 0.73)
			_ribbon(p,end,0.015,Color("#c4e9f6",dim*(0.46 if heavy else 0.33)))
	if snow: return
	var splashes := 0
	for p: Vector2i in _lanes:
		if s.blocks.has(p) or Vector2(p).distance_squared_to(s.pos)>20: continue
		# The final falling streak and the spreading ring share an impact
		# location. Keep the wind slope consistent with the sheet above.
		var rate := 1.73 if heavy else 1.11
		var phase := t*rate+float(posmod(hash(p),81))*0.226
		var age := fposmod(phase,1.0)/rate-0.18
		var center := WetPath.basin(p)
		center.y=0.013
		if preload("res://community/rain_shelter.gd").covered(s,center):continue
		center+=Vector3(sin(floorf(phase)*14.9),0,cos(floorf(phase)*8.7))*0.036
		if age<0.0:
			var line := Vector3(0.23,1.0,0.0)
			var drop := center-line*age*speed
			_ribbon(drop,drop+line*0.24,0.014,Color("#c4e9f6",0.32))
		else:
			var spread := age/(1.0/rate-0.18)
			_arc(center,0.028+spread*0.133,phase,TAU,Color("#abdaff",(1.0-spread)*(0.49 if heavy else 0.34)),7)
		splashes+=1
		if splashes>=(9 if heavy else 5): break

func _motes(s: State,t: float) -> void:
	var inside := s.mode in ["room","dungeon"]
	var night := s.minute<360 or s.minute>=1080
	var ember := Color("#cbb5ff") if s.mode=="shadow_field" else Color("#ffda86")
	for i in (10 if inside else 26):
		var phase := i*17.351+t*(0.64+i%3*0.13)
		var intensity := smoothstep(-0.3,1,sin(phase))
		if intensity < 0.08:
			continue
		var x := fposmod(i*11.15-s.pos.x+9.0,18.0)-9.0
		var z := fposmod(i*7.44-s.pos.y+9.0,18.0)-9.0
		var p := _at(s.pos+Vector2(x,z),1.14)+Vector3(cos(phase),sin(i+phase*.4),sin(phase*0.45))*0.73
		_glint(p,0.019,0.029,Color(ember,intensity))
		if night or inside:
			_glint(p,0.059,0.059,Color(ember,intensity*0.16))

# Steam rises from the four soup bowls. Ribbon width and opacity are
# continuous along the wisp to avoid a ring of intersecting billboards.
func _hot_supper(t:float)->void:
	for table:float in [-5.0,-3.0,3.0,5.0]:
		for j in 2:
			var phase:=t*1.73+table*2.32+4.1*j
			var last:=Vector3(table,0.93,1.887)
			var wing:=_camera.x*.009
			for i in range(1,10):
				var u:=float(i)/9.0
				var bend:=sin(phase-u*5.64)*u*.066
				var end:=Vector3(table-.025+j*.053+bend,.935+u*(.414+.057*sin(phase)),1.887+.03*u*sin(u*4.0+phase))
				var w:=_camera.x*(.012+.061*u)
				var ink:=Color("#ffe5c0",.093*pow(1.0-u,1.17)*(.83+.17*sin(phase+u*4)))
				_tri(last-wing,last+wing,end+w,ink)
				_tri(last-wing,end+w,end-w,ink)
				last=end
				wing=w

func _chimneys(s: State,world: RefCounted,t: float) -> void:
	for site: Dictionary in world.anchors:
		if site.kind!="room" or Vector2(site.p).distance_squared_to(s.pos)>225.0: continue
		var pub: bool = site.art=="tavern"
		var chimney := _at(site.p,4.68 if pub else (4.28 if site.art=="shop" else 4.52))
		chimney += Vector3(0.88 if pub else -0.86,0,-0.43)
		for i in 8:
			var u := fposmod(t*0.32+float(i)*0.125+chimney.x,1.0)
			var p := chimney+Vector3(-0.6*u*u+0.08*sin(7*u+t),u*1.75,0.08*cos(t+9*u))
			var color := Color("#d4d0c8",0.16*sin(PI*pow(u,0.6)))
			var radius := lerpf(0.07,0.34,u)
			for j in 7:
				var a := TAU*float(j)/7.0+u
				var b := a+TAU/7.0
				_tri(p,p+(_camera.x*cos(a)+_camera.y*sin(a))*radius,p+(_camera.x*cos(b)+_camera.y*sin(b))*radius,color)

func _flock(s: State,t: float,world: RefCounted = null) -> void:
	var flight := fposmod(t+2.84,19.0)
	if flight>7.0 or s.region not in [0,1,3,6]:
		return
	# Establish the flight corridor once per pass so birds never turn or
	# accelerate when the player moves. Each successive pass reverses course.
	var pass_no := floori((t+2.84)/19.0)
	var token := hash([s.get_instance_id(),s.day,pass_no])
	if _flight_id!=token:
		_flight_id = token
		_flight_origin = s.pos
	# A seed and day give one world bearing. Orbit changes visibility,
	# never the birds' course or their shadows.
	var bearing:=float(posmod(hash([s.seed_value,s.day]),360))*PI/180.
	var forward := Vector3.RIGHT.rotated(UP,bearing)*(1.0 if pass_no%2==0 else -1.0)
	var wing := forward.cross(UP)
	var winter := int((s.day-1)/7.0)%4==3
	for i in 3:
		var u := flight*4.4-14.0-i*0.93
		var beat := flight*13.3-float(i)*1.15
		var flap := sin(beat)*smoothstep(-0.97,0.08,cos(flight*3.0+i*0.43))
		var cross := sin(flight*1.6+i)*0.32+float(i%2)*1.15-i*0.22
		var center := _at(_flight_origin,3.28+0.19*cos(flight*2.0+i)-0.044*flap)+forward*u+wing*cross
		var nose := center+forward*0.197
		var tail := center-forward*0.143
		var delta := center-_at(s.pos,1.0)
		var projection := Vector2(delta.dot(_camera.x),delta.dot(_camera.y))
		var alpha := lerpf(0.18,1.0,smoothstep(0.33,1.32,projection.length()))
		var cap := Color("#20203a",alpha)
		var breast := Color("#f3dbc0" if winter else "#e8904e",alpha)
		var mantle := Color("#789198" if winter else "#556483",alpha)
		# World-space keels and shoulders preserve the same silhouette from
		# a side or overhead view, including when turning back towards a bird.
		var back:=center+UP*.063
		var keel:=center-UP*.069
		var bill:=nose+forward*.104
		for flank:Vector3 in [center+wing*.07,center-wing*.07]:
			_tri(tail,flank,back,mantle)
			_tri(nose,back,flank,cap)
			_tri(tail,keel,flank,cap)
			_tri(nose,flank,keel,breast)
		_tri(nose+UP*.023-wing*.026,bill,nose-UP*.023+wing*.026,Color("#f4bb5e",alpha))
		for k: float in [-1.0,1.0]:
			var dir := wing*k
			var elbow := center+dir*0.237+UP*(0.06+flap*0.12)+forward*0.097
			var bend := elbow-forward*0.185
			var tip := center+dir*0.533-forward*0.14+UP*(flap*0.245)
			_tri(center+forward*0.081,elbow,tail,mantle)
			_tri(tail,elbow,bend,Color(mantle.darkened(0.28),alpha))
			_tri(bend,elbow,tip,cap)
			_tri(bend,bend-forward*0.061,tip-forward*0.061,cap)
			_tri(elbow,elbow.lerp(bend,0.36),tip.lerp(elbow,0.39),Color("#efe6ca",alpha))
			_tri(tail,tail+dir*0.089-forward*0.191,center+dir*0.046,cap)
		if world:
			var ground := Vector2(center.x,center.z)
			var cell := Vector2i(ground.round())
			var tile: Dictionary = world.tile(cell)
			if not tile.get("solid",false) and not s.blocks.has(cell) and tile.get("ground","") in ["grass","road"]:
				var foot := _at(ground,0.016)
				var base := forward*0.13
				var span := wing*(0.38-absf(flap)*0.085)
				var tint := Color("#171832",0.23)
				_tri(foot-base,foot+base,foot+span,tint)
				_tri(foot-base,foot+base,foot-span,tint)
