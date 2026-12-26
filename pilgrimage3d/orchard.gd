extends Node3D
## A fruiting bough is separate from the tree's growth mesh so canopy
## cutaways and felling remain authoritative. Dropped fruit is visual only.
const Geometry = preload("res://pilgrimage3d/hero_mesh.gd")
const Fruit = preload("res://journey/orchard.gd")
const State = preload("res://core/state.gd")
const UP := Vector3.UP
const TIPS := [Vector3(0.84,1.62,0.34),Vector3(0.22,1.81,0.99),Vector3(-0.52,1.54,0.83)]
const DURATION := 1.46
const RED := Color("#e83d33")
static var _fruit: ArrayMesh
static var _bare: ArrayMesh
static var _single: ArrayMesh
var _branches: Dictionary = {}
var _fall: Array[MeshInstance3D] = []
var _grove := preload("res://pilgrimage3d/coppice.gd").new()
var _state := 0
var _cell := Vector2i.MAX
var _count := -1
var _refresh := 0.0

static func build_apple(g: Geometry,p: Vector3,r: float) -> void:
	g.loft([[p.y-r*0.84,r*0.37,r*0.35,p.x,p.z],
		[p.y-r*0.42,r*0.82,r*0.80,p.x,p.z],
		[p.y+r*0.16,r,r,p.x,p.z],
		[p.y+r*0.69,r*0.83,r*0.79,p.x,p.z],
		[p.y+r*0.88,r*0.46,r*0.45,p.x,p.z],
		[p.y+r*0.65,r*0.13,r*0.13,p.x,p.z]],RED,9)
	g.tube([p+r*UP*0.68,p+Vector3(0.21,1.33,0)*r],[r*0.107,r*0.061],Color("#663828"),5)
	g.ell(p+Vector3(-0.28,1.14,0)*r,Vector3(0.54,0.10,0.23)*r,Color("#a9cf45"),Vector3(0.26,0,-0.31),6)
	g.ell(p+Vector3(0.22,0.54,0.836)*r,Vector3(0.22,0.12,0.06)*r,Color("#ffe6ab"),Vector3(-0.49,0.18,-0.16),5)

static func _branch(full: bool) -> ArrayMesh:
	var g := Geometry.new()
	for p: Vector3 in TIPS:
		var stem := p+UP*0.17
		var limb := Vector3(p.x*0.52,p.y+0.14,p.z*0.52)
		var root := Vector3(0,limb.y-0.32,0)
		g.tube([root,limb,stem],[0.076,0.044,0.015],Color("#804325"),5)
		for side: int in [-1,1]:
			var tip := stem+Vector3(0.31*side,0.23,0.06)
			var center := stem.lerp(tip,0.46)
			var half := Vector3(0.064,-0.034*side,0.098)
			g.tri(stem,center+half,tip,Color("#719942"))
			g.tri(stem,tip,center-half,Color("#c3d95d"))
		if full: build_apple(g,p,0.151)
	return g.finish()

func _piece(label: String) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = label
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(item)
	return item

func _scan(s: State,objects: Dictionary) -> void:
	var keep := {}
	for entry: Dictionary in objects.values():
		if not entry.tree or s.pos.distance_squared_to(entry.p)>225.0: continue
		var p := Vector2i(entry.p)
		if not Fruit.bears(s.seed_value,p,entry.anchor.region): continue
		keep[p] = true
		if _branches.has(p): continue
		if not _fruit:
			_fruit = _branch(true)
			_bare = _branch(false)
		var branch := _piece("AppleBough")
		branch.position = Vector3(p.x,0,p.y)
		_branches[p] = branch
	for p: Vector2i in _branches.keys():
		if not keep.has(p):
			_branches[p].queue_free()
			_branches.erase(p)

func sync(s: State,objects: Dictionary,reduced: bool,camera: Camera3D,hero: Node3D = null) -> void:
	_grove.sync(s,objects,self,reduced)
	var orchard := s.mode=="field"
	visible = orchard
	if not orchard:
		_cell = Vector2i.MAX
		if s.has_meta(Fruit.ACTION): s.remove_meta(Fruit.ACTION)
		return
	var cell := Vector2i(s.pos.floor())
	if _state!=s.get_instance_id() or cell!=_cell or _count!=objects.size() or s.elapsed>=_refresh:
		_cell = cell
		_count = objects.size()
		_state = s.get_instance_id()
		_refresh = s.elapsed+0.24
		_scan(s,objects)
	for p: Vector2i in _branches:
		var bough: MeshInstance3D = _branches[p]
		var tree: Dictionary = objects.get(p,{})
		bough.visible = not tree.is_empty() and tree.tree and tree.fade<=0.23
		if bough.visible:
			var model := _fruit if Fruit.ripe(s,p) else _bare
			if bough.mesh!=model: bough.mesh = model
			bough.basis = tree.node.basis
	for apple: MeshInstance3D in _fall:
		apple.hide()
	if not s.has_meta(Fruit.ACTION): return
	var action: Dictionary = s.get_meta(Fruit.ACTION)
	var age: float = s.elapsed-action.at
	if reduced or age>=DURATION or age<0 or s.day!=action.day or s.pos.distance_squared_to(Vector2(action.p))>16.0:
		s.remove_meta(Fruit.ACTION)
		return
	_drop(s,action,age,camera,hero)

func _drop(s: State,action: Dictionary,t: float,camera: Camera3D,hero: Node3D) -> void:
	if not _single:
		var g := Geometry.new()
		build_apple(g,Vector3.ZERO,0.151)
		_single = g.finish()
	var p: Vector2i = action.p
	var origin := Vector3(p.x,0,p.y)
	var pack := Vector3(s.pos.x,1.02,s.pos.y)-camera.global_basis.x*0.15
	var right := camera.global_basis.x
	var hero_close := s.pos.distance_to(Vector2(p))<1.65
	var clear_hand: bool = hero_close and is_instance_valid(hero) and not s.battle.get("moving",false) and not s.battle.get("guard",false)
	for key: String in ["swing","roll","hurt"]:
		if s.battle.get(key,0.0)>0.0: clear_hand = false
	# Once the hand closes, moving away cannot make the same apple fall again.
	var reach: bool = clear_hand and hero.has_method("_reach_food") and not hero._meal.visible and not s.has_meta(&"timber_action")
	if not action.has("hand"):
		action.hand = 0 if reach else -1
		var nearest := INF
		if reach:
			for i: int in TIPS.size():
				var distance := pack.distance_squared_to(origin+TIPS[i])
				if distance<nearest:
					action.hand = i
					nearest = distance
	if not reach and t<0.22: action.hand = -1
	for i: int in TIPS.size():
		if _fall.size()<=i:
			var apple := _piece("Apple")
			apple.mesh = _single
			_fall.append(apple)
		var fruit := _fall[i]
		var start: Vector3 = origin+TIPS[i]
		var dt := maxf(0.0,t-0.24-i*0.05)
		var landing := origin+Vector3(0.54,0.132,0.48)+right*(1-i)*0.38
		var flight := clampf(dt/0.53,0,1)
		var bounce := clampf((dt-0.53)/0.16,0,1)
		var end := start.lerp(landing,flight*flight)+UP*(4*bounce*(1-bounce)*0.132)
		var gather := smoothstep(0.69,1.11,dt)
		var tilt := dt*3.2
		if i==action.hand:
			var grip := start.lerp(pack,smoothstep(0.26,0.74,t))
			var weight := smoothstep(0.0,0.23,t)-smoothstep(0.68,0.92,t)
			end = grip
			if reach and weight>0.0:
				var offset: Vector3 = hero._reach_food(1,hero._body.to_local(grip),Basis(Vector3.BACK,-1.35),weight)
				end += hero._body.global_basis*offset*smoothstep(0.19,0.26,t)
			gather = smoothstep(0.51,0.78,t)
			tilt = 0.0
		else:
			end = end.lerp(pack,gather)+UP*sin(gather*PI)*0.34
		if gather>=1: continue
		var size := 1.0-smoothstep(0.31,1.0,gather)
		fruit.transform = Transform3D(Basis(Vector3.RIGHT,tilt).scaled(Vector3.ONE*size),end)
		fruit.show()
