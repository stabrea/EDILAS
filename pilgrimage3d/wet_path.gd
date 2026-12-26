extends RefCounted
## Local, transient surface contact. The gait owns the stance and the water
## level lives only in the view. No frames, footprints or dye enter a record.
const State = preload("res://core/state.gd")
const Gait = preload("res://pilgrimage3d/hero_gait.gd")
const Swimming = preload("res://journey/swimming.gd")
const LIMIT := 14
const UP := Vector3.UP
const HEEL := Vector3(0,-Gait.SOLE,Gait.HEEL)
const TOE := Vector3(0,-Gait.SOLE,Gait.TOE)
var prints: Array[Dictionary] = []
var revision := 0
var wetness := 0.0
var _mud := [0.0,0.0]
var _source := -1
var _time := -1.0
var _sample := -1.0
var _last := Vector2.INF
var _down := [false,false]
var _rig := -1
var _garment: ShaderMaterial
var _boots: Array[ShaderMaterial] = []
var _amount := -1.0

# Mirrors basin() in ground_finish. Integer coordinates keep this stable on
# either side of a chunk boundary. The noisy shoreline lies outside the core.
static func basin(cell: Vector2i) -> Vector3:
	var x := posmod(cell.x,53)
	var y := posmod(cell.y,53)
	var k := posmod(29*x+43*y+17*x*y+x*x+3*y*y,53)
	if k>=16: return Vector3.ZERO
	return Vector3(cell.x+(k-7)*0.012,0.265+0.005*k,cell.y+((k*7)%13-6)*0.016)

static func surface(tile: Dictionary) -> String:
	if tile.get("solid",false) or tile.get("bridge",false) or tile.has("ridge"): return ""
	var kind: String = tile.get("ground","")
	return kind if kind in ["road","grass","stone"] else ""

func _clear() -> void:
	if not prints.is_empty():
		prints.clear()
		revision += 1
	_down.fill(false)
	_last = Vector2.INF

# Called before the pose to give the cloak the same retained water weight
# as its dye. Repeating a paused frame never advances the drying clock.
func exposure(s: State) -> float:
	var outside := s.mode=="field" or (s.mode=="room" and s.place=="rainmarket")
	var target := 0.0
	if outside:
		match s.weather:
			"drizzle": target = 0.39
			"rain": target = 0.78
			"storm": target = 1.0
	var dt := s.elapsed-_time
	if _source!=s.get_instance_id() or dt<0.0:
		_source=s.get_instance_id()
		_clear()
		_sample=-1.0
		_mud.fill(0.0)
		wetness=target
	elif dt==0.0:
		return wetness
	else:
		wetness=move_toward(wetness,target,dt*(0.43 if target>wetness else 0.055))
		for i in 2:
			_mud[i]=move_toward(_mud[i],0.0,dt*0.046)
	_time=s.elapsed
	if Swimming.active(s):
		wetness=1.0
		_mud.fill(0.0)
	return wetness

func _dress(hero: Node3D) -> void:
	var hips: Node3D = hero._root
	if not is_instance_valid(hips): return
	if _rig!=hips.get_instance_id():
		_rig=hips.get_instance_id()
		_amount=-1.0
		var coat := hero._body.get_node("Tunic") as MeshInstance3D
		# Reuse the workshop shader, vertex finishes and its grain. Only the
		# three sets of uniforms belong to this particular field pilgrim.
		_garment=coat.mesh.surface_get_material(0).duplicate() as ShaderMaterial
		coat.material_override=_garment
		_boots.clear()
		for i in 2:
			for part: MeshInstance3D in [hero._shoulders[i],hero._elbows[i],hero._thighs[i],hero._knees[i]]:
				part.material_override=_garment
			var leather := _garment.duplicate() as ShaderMaterial
			hero._feet[i].material_override=leather
			_boots.append(leather)
	if _amount!=wetness:
		for layer: ShaderMaterial in [_garment,_boots[0],_boots[1],hero._cape.material_override,hero._scarf.material_override]:
			layer.set_shader_parameter(&"wetness",wetness)
		_amount=wetness
	for i in 2:
		if _boots[i].get_shader_parameter(&"mud")!=_mud[i]:
			_boots[i].set_shader_parameter(&"mud",_mud[i])

func sample(s: State, hero: Node3D, world: RefCounted, still: bool) -> void:
	exposure(s)
	if not hero or not is_instance_valid(hero._root): return
	if still or s.mode!="field":
		_clear()
	elif _sample!=s.elapsed:
		var dt := s.elapsed-_sample
		var distance := s.pos.distance_to(_last)
		if dt>0.25 or distance>maxf(0.2,dt*11.0): _clear()
		for j in range(prints.size()-1,-1,-1):
			var mark := prints[j]
			if s.elapsed-mark.time>=mark.life or s.blocks.has(mark.cell):
				prints.remove_at(j)
				revision+=1
		var gait: Gait = hero._gait
		var moving: bool = hero.visible and hero._travel and gait._time==s.elapsed and gait._moving
		if moving and _last.is_finite() and distance>0.0001 and s.weather in ["rain","storm","drizzle"]:
			for i in 2:
				if gait._planted[i] and not _down[i]:
					_plant(s,hero._feet[i].global_transform,i,world,gait.run)
				_down[i]=gait._planted[i]
		else:
			_down.fill(false)
		_last=s.pos
	_sample=s.elapsed
	_dress(hero)

func _plant(s: State, boot: Transform3D, i: int, world: RefCounted, run: float) -> void:
	var heel := boot*HEEL
	var toe := boot*TOE
	# Project the boot around the heel or toe actually touching the ground.
	var contact := heel if heel.y<toe.y else toe
	if absf(contact.y)>0.008: return
	var forward := boot.basis.z.slide(UP).normalized()
	var center := contact+forward*(0.151 if heel.y<toe.y else -0.151)
	center.y=0.006
	var cell := Vector2i(Vector2(center.x,center.z).round())
	if s.blocks.has(cell): return
	var kind := surface(world.tile(cell) if world else s.tile(cell))
	if kind.is_empty(): return
	var pool := basin(cell) if kind!="stone" else Vector3.ZERO
	var inset := pool.y*0.78-(center-pool).slide(UP).length()
	var splash := inset>0.0
	var earth := kind=="grass"
	var strength: float = _mud[i]
	if splash:
		_mud[i]*=0.24
	elif earth:
		_mud[i]=minf(1.0,strength+0.53)
	else:
		_mud[i]*=0.61
	var tint := Color("372014") if earth or strength>0.2 else Color("132231")
	var pressure := (0.68 if earth else 0.32+0.31*strength)*(0.78+0.22*run)
	if splash: pressure*=0.35
	var life := 0.81 if splash else (4.2 if earth else 1.83+1.15*strength)
	if prints.size()>=LIMIT: prints.pop_front()
	prints.append({"cell":cell,"time":s.elapsed,"life":life,"center":center,"forward":forward,
		"foot":i,"tint":tint,"alpha":pressure,"pool":inset,"soil":earth,"run":run})
	revision+=1

func draw(air: Node3D, t: float) -> void:
	for mark: Dictionary in prints:
		var age: float = t-mark.time
		var fade := 1.0-smoothstep(0.19,1.0,age/mark.life)
		var p: Vector3 = mark.center
		var f: Vector3 = mark.forward
		var r := UP.cross(f)*(1.0 if mark.foot==1 else -1.0)
		var ink := Color(mark.tint,mark.alpha*fade)
		# Heel block, tapered waist and rounded forefoot. Separate tread bars
		# leave narrow dry seams across the press, including on tight turns.
		_bar(air,p,r,f,-0.147,-0.127,0.031,0.058,ink)
		_bar(air,p,r,f,-0.127,-0.056,0.058,0.061,ink)
		_bar(air,p+r*0.025,r,f,-0.053,-0.012,0.028,0.019,Color(ink,ink.a*0.58))
		_bar(air,p,r,f,-0.009,0.046,0.058,0.075,ink)
		_bar(air,p,r,f,0.052,0.105,0.075,0.065,ink)
		_bar(air,p,r,f,0.11,0.149,0.063,0.027,ink)
		if age<0.45 and mark.pool>0.0:
			var u := age/0.45
			var radius := lerpf(0.028,minf(0.193,0.048+mark.pool),sqrt(u))
			air._arc(p+UP*0.006,radius,0.0,TAU,Color("c8ecff",0.61*(1.0-u)),12)
		if age<0.32 and (mark.pool>0.0 or mark.soil):
			for j in (5 if mark.pool>0.0 else 3):
				var speed: float = (1.1+0.14*(j%3)+0.18*mark.run)*(1.0 if mark.pool>0.0 else 0.67)
				var high: float = age*(speed-4.905*age)
				if high<=0.0: continue
				var axis := r.rotated(UP,2.40*j)
				var drop: Vector3 = p+axis*(0.064+age*0.62)+UP*high-f*age*0.17
				air._glint(drop,0.012,0.017,Color("b4dbe7",0.79) if mark.pool>0.0 else ink)

static func _bar(air: Node3D,p: Vector3,r: Vector3,f: Vector3,z0: float,z1: float,w0: float,w1: float,ink: Color) -> void:
	var a := p+f*z0
	var b := p+f*z1
	air._tri(a-r*w0,a+r*w0,b+r*w1,ink)
	air._tri(a-r*w0,b+r*w1,b-r*w1,ink)
