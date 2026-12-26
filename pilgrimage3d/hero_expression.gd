extends RefCounted
## Cosmetic animation state, never serialized. Observe changes, not presence:
## loading an older record must not replay the moment the family grew.
const State = preload("res://core/state.gd")
const Geometry = preload("res://pilgrimage3d/hero_mesh.gd")
const Face = preload("res://pilgrimage3d/hero_face.gd")
const DURATION := 3.4
var blink_delay := 0.0
var _owner := 0
var _place := ""
var _joined := 0
var _bound := false
var _start := -10.0
var _release := false
var _age := DURATION
var _tear: MeshInstance3D
const Motion = preload("res://pilgrimage3d/face_motion.gd")
var _target := Vector3.INF
var _waking := 1.

func focus(world_target := Vector3.INF) -> void:
	_target = world_target

func wake(progress: float) -> void:
	_waking = clampf(progress,0.,1.)

func observe(s: State,quiet: bool) -> void:
	var home: Variant=s.flags.get("household_v1")
	var pact: Variant=s.flags.get("covenant")
	var day: Variant=home.get("joined",0) if home is Dictionary else 0
	var joined: int=day if day is int and day>0 and day<=s.day else 0
	var branch: Variant=pact.get("branch","") if pact is Dictionary else ""
	var place:=s.place if s.mode=="room" else ""
	if quiet or s.get_instance_id()!=_owner or place!=_place or s.elapsed<_start:
		_start=-10.0
	elif (place=="home" and _joined==0 and joined==s.day) or (place=="world_tree" and _bound and branch=="freed"):
		_start=s.elapsed
		_release=place=="world_tree"
	_age=clampf(s.elapsed-_start,0.0,DURATION)
	_owner=s.get_instance_id()
	_joined=joined
	_bound=branch=="bound"
	_place=place

func rebuild(head: MeshInstance3D, geo: Geometry, look: Dictionary, detail: bool, years: int) -> void:
	var anchors := {}
	Face.build(geo,look,detail,years,[],anchors)
	head.mesh = Motion.bake(geo.finish(),anchors)

func _attach(head: MeshInstance3D) -> void:
	# One tiny convex droplet. The bevel catches the window and the bright
	# front facet keeps its outline against the pilgrim’s hood.
	var gem:=Geometry.new()
	var rim: Array[Vector3]=[Vector3(0,1.85,0),Vector3(0.86,0,0),Vector3(0,-0.84,0),Vector3(-0.86,0,0)]
	for i in 4:
		var shade: Color=[Color("#c6f8ff"),Color("#57b4d5"),Color("#4b97c3"),Color("#b5def2")][i]
		gem.tri(rim[i],rim[(i+1)%4],Vector3(0,0,0.68),shade)
	gem.tri(Vector3(-0.2,0.1,0.57),Vector3(0.02,0.5,0.55),Vector3(-0.01,0.06,0.72),Color.WHITE)
	_tear=MeshInstance3D.new()
	_tear.mesh=gem.finish()
	_tear.name="Teardrop"
	_tear.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(_tear)

func pose(head: MeshInstance3D,time: float,action: String,quiet: bool,detail: bool,
		phase := 0., drinking := false, bite := -1.) -> void:
	var blink:=0.0
	var smile:=0.0
	var drop:=false
	if not quiet:
		if _age<DURATION and action=="idle":
			blink=maxf(blink,smoothstep(0.35,0.55,_age)-smoothstep(0.88,1.22,_age))
			smile=(smoothstep(0.12,1.3,_age)-smoothstep(2.26,DURATION,_age))*(0.55 if _release else 1.0)
			head.rotation.x+=(0.17 if _release else 0.11)*sin(PI*_age/DURATION)
			head.rotation.z-=0.09*smile
			drop=_age>0.83 and _age<2.84
	var activity := "drink" if action=="eat" and drinking else action
	Motion.pose(head,time+blink_delay,activity,phase,quiet,_target,_waking,blink,smile,bite)
	if drop:
		if not is_instance_valid(_tear):_attach(head)
		var t:=clampf((_age-0.83)/2.01,0.0,1.0)
		var path:=t*t
		_tear.position=Vector3(0.047+0.012*sin(path*PI),-0.021-path*0.089,0.119-0.024*path+0.002*sin(PI*path))
		_tear.scale=Vector3.ONE*(0.006 if detail else 0.0105)*(smoothstep(0,0.17,t)-smoothstep(0.76,1.0,t))
	if is_instance_valid(_tear):_tear.visible=drop
