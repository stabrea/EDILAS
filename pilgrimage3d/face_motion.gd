extends RefCounted
## Local deformations in the same millimetre frame as the face sculpt.
## Residents share the immutable mesh. Their weights live on each instance.
const Sculpt = preload("res://pilgrimage3d/hero_sculpt.gd")
const KEYS := ["Blink","Smile","LookAcross","LookUp","Jaw","Brow"]
const LIP_ROWS := 9

static func bake(rest: ArrayMesh, landmarks: Dictionary) -> ArrayMesh:
	var parts: Array = landmarks.parts
	var scale: Vector3 = landmarks.get("scale", Vector3.ONE)
	var shift: Vector3 = landmarks.get("shift", Vector3.ZERO)
	var data := rest.surface_get_arrays(0)
	var verts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var across_light := normals.duplicate()
	var up_light := normals.duplicate()
	var jaw_light := normals.duplicate()
	var blink := verts.duplicate()
	var smile := verts.duplicate()
	var across := verts.duplicate()
	var up := verts.duplicate()
	var jaw := verts.duplicate()
	var brow := verts.duplicate()
	for offset: int in [0,6]:
		for i in range(parts[offset],parts[offset+5]):
			var v := (verts[i]-shift)/scale*1000.
			var x := absf(v.x)
			var u := clampf((x-Sculpt.INNER)/Sculpt.WIDTH,0.,1.)
			var arch := 4.*u*(1.-u)
			var seam := -11.+3.3*u-3.2*arch
			var corner := smoothstep(18.,78.,x)
			if i>=parts[offset+3] and i<parts[offset+4]:
				var inner := 1.-corner
				smile[i].y += (.009*inner+.002)*scale.y
				brow[i] += Vector3(signf(v.x)*1.6*inner,7.8*inner+1.9*corner,0.)*.001*scale
				continue
			if i>=parts[offset+4] and (i-parts[offset+4])%2==1:
				continue
			smile[i].y += (.004*u-.00014*(v.y+12.))*scale.y
			var lash: bool = i>=parts[offset+1] and i<parts[offset+2]
			var iris: bool = i>=parts[offset+2] and i<parts[offset+3]
			var fold: bool = i>=parts[offset+4]
			if lash:
				seam += .09*(v.y+8.)
			blink[i] += Vector3(0,seam-v.y,1. if fold or lash else (-5. if iris else -3.))*.001*scale
			if iris:
				# The limbus follows the convex cornea. Keep the clipped upper
				# and lower rim on their respective eyelids as the pupil moves.
				var dx := 5.6
				var rim := smoothstep(3.1,6.3,absf(v.y+8.))
				var dy := lerpf(2.65,.66,rim)
				across[i] += Vector3(dx,0,-dx*signf(v.x)*(.25+.032*(x-Sculpt.CENTER)))*.001*scale
				up[i] += Vector3(0,dy,-dy*.032*(v.y+9.))*.001*scale
				across_light[i] = (normals[i]+Vector3.RIGHT*.032*dx).normalized()
				up_light[i] = (normals[i]+Vector3.UP*.032*dy).normalized()
			else:
				up[i].y += .00066*arch*scale.y
	for i in range(parts[12],parts[13]):
		var v := (verts[i]-shift)/scale
		var u := smoothstep(0.,.043,absf(v.x))
		smile[i] += Vector3(v.x*u*.12,(.011 if v.x<0 else .013)*u,.001)*scale
		var row: int = (i-parts[12])%LIP_ROWS
		var drop: float = [0.,-.5,-1.1,1.15,1.55,12.8,14.3,14.1,13.][row]
		var inset: float = [0.,0.,0.,0.,.25,1.9,2.8,3.,3.3][row]
		var fullness := clampf(1.-pow(v.x/.036,2.),0.,1.)
		jaw[i] += Vector3(-.085*v.x,-.001*(drop*fullness+4.*(1.-fullness)),-inset*.001*fullness)*scale
	# Keep the nose, hairline, jewellery and hood stationary. The hinge is
	# beside the ear. The front of the chin drops and rolls back under it.
	for i in landmarks.beard_end:
		if i>=landmarks.skull_end and i<parts[13]:
			continue
		var v := (verts[i]-shift)/scale
		var hinge := smoothstep(.004,.111,v.z)*smoothstep(.066,.115,-v.y)
		if i>=parts[13] and v.y>-.088:
			hinge = 0.
		var travel := Vector3(-.011*v.x,-.0145,-.0068*smoothstep(.078,.143,-v.y))
		jaw[i] += travel*hinge*scale
		jaw_light[i] = normals[i].rotated(Vector3.RIGHT,.12*hinge)
		if i<landmarks.skull_end:
			var cheek := smoothstep(.066,.11,v.z)*exp(-pow((absf(v.x)-.06)/.029,2.)-pow((v.y+.056)/.028,2.))
			smile[i] += Vector3(signf(v.x)*.001,.005,.0028)*cheek*scale
	var mesh := ArrayMesh.new()
	var shapes: Array[Array] = []
	for key: String in KEYS:
		mesh.add_blend_shape(key)
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var lighting := [normals,normals,across_light,up_light,jaw_light,normals]
	for positions: PackedVector3Array in [blink,smile,across,up,jaw,brow]:
		var target: Array = []
		target.resize(Mesh.ARRAY_MAX)
		target[Mesh.ARRAY_VERTEX] = positions
		target[Mesh.ARRAY_NORMAL] = lighting[shapes.size()]
		shapes.append(target)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,shapes)
	mesh.surface_set_material(0,rest.surface_get_material(0))
	return mesh

static func _fixation(time: float) -> Vector2:
	# Short saccades separated by uneven holds. No noise or frame deltas,
	# so a paused conversation holds the exact same expression.
	var t := fposmod(time,10.9)
	var glance := smoothstep(.84,.93,t)-smoothstep(2.28,2.39,t)
	var down := smoothstep(3.57,3.73,t)-smoothstep(4.36,4.46,t)
	var aside := smoothstep(6.03,6.12,t)-smoothstep(7.88,7.99,t)
	var flick := smoothstep(9.41,9.5,t)-smoothstep(9.91,10.,t)
	return Vector2(.49*glance-.31*down-.59*aside+.26*flick,.14*glance-.52*down+.18*aside-.25*flick)

static func pose(head: MeshInstance3D,time: float,action: String,phase: float,quiet: bool,
		target := Vector3.INF, waking := 1., blink := 0., smile := 0., bite := -1.) -> void:
	if head.get_blend_shape_count()!=KEYS.size():
		return
	var gaze := Vector2.ZERO
	var jaw := 0.
	var brow := 0.
	if not quiet:
		var cycle := fposmod(time,13.87)
		for onset: float in [3.55,7.12,7.42,12.68]:
			var p := cycle-onset
			blink = maxf(blink,smoothstep(0,.07,p)-smoothstep(.1,.22,p))
		gaze = _fixation(time)
		if target.is_finite() and head.is_inside_tree():
			var local := head.to_local(target)-Vector3(0,-.008,.117)
			if local.z>.015:
				var aim := Vector2(local.x*1.62,local.y*2.1)/local.z
				gaze = aim.limit_length(.89)+gaze*.11
		brow = .16*gaze.y+.08*sin(time*1.44)
		match action:
			"eat","drink":
				var lift := smoothstep(.08,.35,phase)-smoothstep(.68,.97,phase)
				gaze = gaze.lerp(Vector2(.13,-.93),lift)
				brow -= .27*lift
				if bite>=0.:
					jaw = bite
				elif action=="drink":
					jaw = lift*(.18+.085*sin(phase*PI*12.))
				else:
					var chew := smoothstep(.55,.61,phase)-smoothstep(.85,.98,phase)
					jaw = smoothstep(.21,.39,phase)-smoothstep(.51,.63,phase)
					jaw += chew*(.21+.17*sin((phase-.5)*PI*13.))
			"hit","hurt":
				var wince := smoothstep(0.,.11,phase)-smoothstep(.33,.85,phase)
				blink = maxf(blink,wince)
				brow = -.86*wince
				jaw = .53*wince
			"attack","guard","windup","chop","cast":
				brow = -.56-.17*sin(phase*PI)
				blink = maxf(blink,.13*sin(phase*PI))
				gaze *= .25
			"death":
				blink = maxf(blink,smoothstep(.08,.6,phase))
			"fish","sit":
				gaze.y -= .36
			"sleep":
				blink = 1.
		if waking<1.:
			var open := smoothstep(.08,.38,waking)
			var flutter := smoothstep(.39,.46,waking)-smoothstep(.5,.68,waking)
			blink = maxf(blink,1.-open+.76*flutter)
			brow = .66*(smoothstep(.24,.54,waking)-smoothstep(.68,1.,waking))
			gaze = gaze.lerp(Vector2(-.35,-.68),1.-smoothstep(.5,.98,waking))
	blink = clampf(blink,0.,1.)
	gaze = gaze.limit_length(1.)*(1.-blink)
	_weight(head,0,blink)
	_weight(head,1,smile*(1.-blink))
	_weight(head,2,gaze.x)
	_weight(head,3,gaze.y)
	_weight(head,4,clampf(jaw,0.,1.))
	_weight(head,5,brow)

static func _weight(head: MeshInstance3D,key: int,value: float) -> void:
	if not is_equal_approx(head.get_blend_shape_value(key),value):
		head.set_blend_shape_value(key,value)
