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
var _last := Vector2.ZERO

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

# Two independent shape keys alter just the eyes, brows and lips. The hood,
# nose, beard, piercings and paint keep their resting positions.
func rebuild(head: MeshInstance3D, geo: Geometry, look: Dictionary, detail: bool, years: int) -> void:
	var parts: Array=[]
	Face.build(geo,look,detail,years,parts)
	var rest:=geo.finish()
	var data:=rest.surface_get_arrays(0)
	var verts: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var blink:=verts.duplicate()
	var smile:=verts.duplicate()
	# Sclera, lashes, iris, brow, skin folds. Both lids meet at one arc,
	# with most of the travel in the upper lid. Pin the fold to the socket.
	for offset in [0,6]:
		for i in range(parts[offset],parts[offset+5]):
			var v:=verts[i]
			var u:=clampf((absf(v.x)-0.022)/0.055,0.0,1.0)
			var bow:=4.0*u*(1.0-u)
			var seam:=-0.011+0.005*u-0.004*bow
			if i>=parts[offset+3] and i<parts[offset+4]:
				smile[i].y+=0.009*(1.0-smoothstep(0.018,0.078,absf(v.x)))+0.002
				continue
			if i>=parts[offset+4] and (i-parts[offset+4])%2==1:
				continue
			smile[i].y+=0.004*u-0.14*(v.y+0.012)
			blink[i].y=seam
			if i>=parts[offset+4]:
				blink[i].z+=0.001
			elif i>=parts[offset+1] and i<parts[offset+2]:
				blink[i].y+=0.09*(v.y+0.008)
				blink[i].z+=0.001
			else:
				blink[i].z-=0.003
	for i in range(parts[12],parts[13]):
		var u:=smoothstep(0.0,0.043,absf(verts[i].x))
		smile[i].y+=(0.011 if verts[i].x<0 else 0.013)*u
		smile[i].x*=1.0+u*0.12
		smile[i].z+=0.001
	var mesh:=ArrayMesh.new()
	mesh.add_blend_shape("Blink")
	mesh.add_blend_shape("Smile")
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var shapes: Array[Array]=[]
	for variant: PackedVector3Array in [blink,smile]:
		var target: Array=[]
		target.resize(Mesh.ARRAY_MAX)
		target[Mesh.ARRAY_VERTEX]=variant
		target[Mesh.ARRAY_NORMAL]=data[Mesh.ARRAY_NORMAL]
		shapes.append(target)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,shapes)
	mesh.surface_set_material(0,rest.surface_get_material(0))
	head.mesh=mesh
	_last=Vector2.INF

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

func pose(head: MeshInstance3D,time: float,action: String,quiet: bool,detail: bool) -> void:
	var blink:=0.0
	var smile:=0.0
	var drop:=false
	if not quiet:
		var cycle:=fposmod(time+blink_delay,13.87)
		# Alternate a held gaze and a quick double blink. Absolute time
		# guarantees that pausing, replay and reduced motion agree.
		for onset: float in [3.55,7.12,7.42,12.68]:
			var phase:=cycle-onset
			blink=maxf(blink,smoothstep(0,0.07,phase)-smoothstep(0.1,0.22,phase))
		if _age<DURATION and action=="idle":
			blink=maxf(blink,smoothstep(0.35,0.55,_age)-smoothstep(0.88,1.22,_age))
			smile=(smoothstep(0.12,1.3,_age)-smoothstep(2.26,DURATION,_age))*(0.55 if _release else 1.0)
			head.rotation.x+=(0.17 if _release else 0.11)*sin(PI*_age/DURATION)
			head.rotation.z-=0.09*smile
			drop=_age>0.83 and _age<2.84
	var weights:=Vector2(blink,smile*(1.0-blink))
	if weights!=_last:
		head.set_blend_shape_value(0,weights.x)
		head.set_blend_shape_value(1,weights.y)
		_last=weights
	if drop:
		if not is_instance_valid(_tear):_attach(head)
		var t:=clampf((_age-0.83)/2.01,0.0,1.0)
		var path:=t*t
		_tear.position=Vector3(0.047+0.012*sin(path*PI),-0.021-path*0.089,0.119-0.024*path+0.002*sin(PI*path))
		_tear.scale=Vector3.ONE*(0.006 if detail else 0.0105)*(smoothstep(0,0.17,t)-smoothstep(0.76,1.0,t))
	if is_instance_valid(_tear):_tear.visible=drop
