extends MultiMeshInstance3D
## One instanced crowd. Walk phase is integrated from the distance a resident
## actually travelled, so the map can never advance a job or a daily routine.
const Figure = preload("res://pilgrimage3d/figure_mesh.gd")
const INK := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never;
varying float height;
void vertex() {
	height = VERTEX.y;
	float side = sign(VERTEX.x);
	float swing = side * (INSTANCE_CUSTOM.x * 2.0 - 1.0);
	float foot = step(0.,height) * (1.0 - smoothstep(0.12,0.78,height));
	float hand = step(0.,height) * smoothstep(0.24,0.33,abs(VERTEX.x)) * (1.0 - smoothstep(0.89,1.34,VERTEX.y));
	VERTEX.z += swing * (foot * 0.37 - hand * 0.26);
	VERTEX.y += foot * max(0.0, side * (INSTANCE_CUSTOM.y * 2.0 - 1.0)) * 0.18;
}
void fragment() {
	// On compatibility renderers the packed instance data can replace
	// vertex colour. Use height for the three bands of phosphor instead.
	vec3 cloth = mix(vec3(0.08,0.84,0.59),vec3(0.47,1.,0.73),smoothstep(.46,.81,height));
	ALBEDO = height < 0. ? vec3(.01,.065,.095) : mix(cloth,vec3(1.,1.,.91),step(1.36,height));
	ALPHA = 1.0;
}
"""
var positions: Dictionary[String,Vector2] = {}
var stride: Dictionary[String,float] = {}
var _last := Vector2i.MAX
var _locals: Dictionary[String,Vector2] = {}
var _walking: Dictionary[String,bool] = {}
var _facing: Dictionary[String,float] = {}

func _init() -> void:
	name = "Residents"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = _figure()
	multimesh.instance_count = 24
	multimesh.visible_instance_count = 0

func _figure() -> Mesh:
	# Slightly wider limbs than the full size rig retain a clean silhouette
	# after reduction to the twelve or so pixels available on a phone.
	var m := Figure.new()
	m.oval(Vector3(0,-.04,0),Vector3(.42,.02,.36),"041723",7,2)
	for d: float in [-1.0,1.0]:
		m.rod(Vector3(d*.11,.82,0),Vector3(d*.16,.075,0),.125,.084,"40e9bd",5)
		m.rod(Vector3(d*.17,1.29,0),Vector3(d*.36,.78,.04),.11,.086,"8fffcb",5)
	m.loft([[.68,.235,.162,0,0],[1.2,.285,.17,0,0],[1.35,.16,.13,0,0]],Color("63ffbd"),6)
	m.oval(Vector3(0,1.57,0),Vector3(.204,.21,.2),"f5fff2",6,4)
	var mesh := m.finish()
	var ink := ShaderMaterial.new()
	ink.shader = Shader.new()
	ink.shader.code = INK
	ink.render_priority = 1
	mesh.surface_set_material(0,ink)
	return mesh

func clear() -> void:
	positions.clear()
	stride.clear()
	_facing.clear()
	_walking.clear()
	_last = Vector2i.MAX

func _actor(actor: Node3D) -> void:
	if actor and actor.is_visible_in_tree():
		var p := actor.global_position
		_locals[String(actor.name)] = Vector2(p.x,p.z)

func _collect(scene: Node, anchors: Array[Dictionary], place: String) -> void:
	_locals.clear()
	if not scene or not scene._cast:
		for a: Dictionary in anchors:
			if a.kind=="npc": _locals[a.id] = Vector2(a.p)
		return
	var bodies: Dictionary = scene._cast._bodies
	for id: String in bodies:
		if not id.begins_with("enemy:") and bodies[id].actor.visible:
			_locals[id] = bodies[id].pos
	if scene._cast._courier.visible: _actor(scene._cast._courier.carrier)
	if scene._passengers:
		for person: Node3D in [scene._passengers.mina,scene._passengers.toma,scene._passengers.suri]:
			_actor(person)
		for person: Node3D in scene._passengers.riders: _actor(person)
	if scene._dressing:
		match place:
			"skyline":
				for person: Node3D in scene._dressing._commute.riders: _actor(person)
			"world_tree": _actor(scene._dressing._guardian)
			"hours_palace": _actor(scene._dressing._king)
			"beast_market":
				for person: Node3D in scene._dressing._folk: _actor(person)

func sync(scene: Node, anchors: Array[Dictionary], place: String, origin: Vector2i,
		known: Dictionary[Vector2i,bool], reduced: bool) -> bool:
	_collect(scene,anchors,place)
	var dirty := origin!=_last
	_last = origin
	var count := 0
	if _locals.size()>multimesh.instance_count:
		multimesh.instance_count = _locals.size()+8
		dirty = true
	for id: String in _locals:
		var p := _locals[id]
		if not known.has(Vector2i(p.round())): continue
		var step := p-Vector2(positions.get(id,p))
		var distance := step.length()
		var moving := not reduced and distance>0.0001 and distance<1.49
		if moving:
			_facing[id] = atan2(step.x,step.y)
		if not positions.has(id) or distance>0 or _walking.get(id,false)!=moving:
			dirty = true
		stride[id] = float(stride.get(id,0.0))+(distance if moving else 0.0)
		_walking[id] = moving
		positions[id] = p
		count += 1
	if count!=positions.size():
		for id: String in positions.keys():
			if not _locals.has(id) or not known.has(Vector2i(_locals[id].round())):
				positions.erase(id)
				stride.erase(id)
				_facing.erase(id)
				_walking.erase(id)
		dirty = true
	if not dirty: return false
	var i := 0
	for id: String in positions:
		var local := positions[id]-Vector2(origin)
		var phase := Vector2.from_angle(stride[id]*TAU/1.42) if _walking[id] else Vector2.ZERO
		var pose := Transform3D(Basis(Vector3.UP,_facing.get(id,0.0)),Vector3(local.x,0,local.y))
		multimesh.set_instance_transform(i,pose)
		multimesh.set_instance_custom_data(i,Color(.5+phase.y*.5,.5+phase.x*.5,0.0,1.0))
		i += 1
	multimesh.visible_instance_count = i
	return true
