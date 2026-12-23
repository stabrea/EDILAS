extends Node3D
## A different geometry for the probe, the aiming beam and the interception.
## No health or collision is owned by the presentation.
const State = preload("res://core/state.gd")
const Watch = preload("res://journey/contact.gd")
const Props = preload("res://pilgrimage3d/arena_grounds_batch.gd")
const Figure = preload("res://pilgrimage3d/figures.gd")
const Y := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const ROSE := Color("fa426e")
const ICE := Color("51f8ee")
const GOLD := Color("ffdb79")
const LILAC := Color("da9af1")
const STEEL := Color("56517c")
const DARK := Color("231b46")
const CREW := Vector3(.0,0,.05)
var _watcher: Figure
var _drone: Node3D
var _petals: Node3D
var _rings: Node3D
var _sectors: Array[Node3D] = []
var _shield: Node3D
var _pad: Node3D
var _signal: MeshInstance3D
var _mesh := ImmediateMesh.new()
var _ink := StandardMaterial3D.new()
var _open := false
var _stamp: Array = []

func _init() -> void:
	name = "Skywatch"
	hide()

func _unit(label: String, parent: Node3D) -> Node3D:
	var item := Node3D.new()
	item.name = label
	parent.add_child(item)
	return item

func _build() -> void:
	_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ink.vertex_color_use_as_albedo = true
	_ink.vertex_color_is_srgb = true
	_ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ink.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_signal = MeshInstance3D.new()
	_signal.name = "Signals"
	_signal.mesh = _mesh
	_signal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_signal)
	_watcher = Figure.new()
	_watcher.configure("elena",false)
	_watcher.name = "DrVale"
	_watcher.position = CREW
	add_child(_watcher)
	_shield = _unit("PrismWard",self)
	_shield.position = CREW
	var b := Props.new()
	for k in 6:
		var axis := X.rotated(Y,TAU*k/6.0)
		var previous := axis*.85+Y*.12
		for j in 6:
			var angle := PI*.5*(j+1)/6.0
			var target := axis*.85*cos(angle)+Y*(.12+1.95*sin(angle))
			b.lit.tube([previous,target],[.012,.012],ICE,4)
			previous = target
		b.lit.ell(axis*.85+Y*.12,Vector3.ONE*.06,GOLD,Vector3.ZERO,6)
	b.ring(Y*.09,.92,.046,STEEL)
	b.commit(_shield)
	# Each returned pulse illuminates one third of the ward around Vale.
	for sector in 3:
		var pane := _unit("Lock"+str(sector+1),_shield)
		_sectors.append(pane)
		for j in 12:
			var theta := TAU*(sector*12+j)/36.0
			var a := X.rotated(Y,theta)*.86+Y*.62
			var edge := X.rotated(Y,theta+TAU/36.0)*.86+Y*.62
			b.lit.tube([a,edge],[.044,.044],ICE,5)
		var d := X.rotated(Y,TAU*(sector+.5)/3.0)
		b.lit.ell(d*.87+Y*.62,Vector3.ONE*.1,GOLD,Vector3.ZERO,6)
		b.commit(pane)
	_drone = _unit("RedSentry",self)
	_petals = _unit("Petals",_drone)
	b.pot(Vector3.ZERO,Vector3(.49,.53,.4),DARK,12)
	b.tube(Z*.21,Z*.39,.47,.38,STEEL,12)
	b.lit.tube([Z*.38,Z*.43],[.39,.34],ROSE,12)
	b.tube(Z*.419,Z*.45,.303,.30,DARK,12)
	b.lit.ell(Z*.471,Vector3(.28,.093,.041),ROSE,Vector3.ZERO,10)
	b.lit.ell(Z*.491,Vector3(.084,.171,.06),GOLD,Vector3.ZERO,8)
	b.commit(_drone)
	for i in 5:
		var v := X.rotated(Z,TAU*i/5.0)
		var tangent := v.cross(Z)
		var tip := v*.98+tangent*.26+Z*.21
		var root := v*.19-Z*.33
		var shoulder := v*.53
		var ridge := shoulder+Z*.04
		b.tri(root,shoulder-tangent*.18,ridge,DARK)
		b.tri(root,ridge,shoulder+tangent*.18,STEEL)
		b.tri(ridge,shoulder-tangent*.18,tip,Color("714699"))
		b.tri(ridge,tip,shoulder+tangent*.18,Color("ab6ca9"))
		b.lit.tube([shoulder-tangent*.12,tip],[.031,.006],LILAC,5)
		b.lit.ell(tip,Vector3.ONE*.04,ROSE,Vector3.ZERO,6)
	b.commit(_petals)
	_rings = _unit("Orison",_drone)
	for i in 2:
		var axis := Basis(X if i==0 else Y,.96)
		for j in 32:
			var a := axis*X.rotated(Z,TAU*j/32.0)
			var edge := axis*X.rotated(Z,TAU*(j+1)/32.0)
			b.lit.tube([a,edge],[.029,.029],GOLD if i==0 else LILAC,5)
			if j%16==0:
				b.lit.ell(a,Vector3.ONE*.11,ROSE,Vector3.ZERO,7)
	b.commit(_rings)
	_pad = _unit("ShieldRelay",self)
	for k in 4:
		var d := X.rotated(Y,TAU*k/4.0)
		var side := d.cross(Y)*.18
		b.lit.tri(d*.82,d*1.24+side,d*1.24-side,GOLD)
	b.commit(_pad)

func _beam(a: Vector3,b: Vector3,radius: float,color: Color) -> void:
	if not _open:
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_ink)
		_open = true
	var side := (b-a).cross(Vector3(.5836,.5646,.5836)).normalized()*radius
	_mesh.surface_set_color(color)
	for point: Vector3 in [a-side,a+side,b+side,b+side,b-side,a-side]:
		_mesh.surface_add_vertex(point)

func _ring(pos: Vector3,radius: float,width: float,arc: float,tint: Color) -> void:
	for k in 36:
		if k/36.0>=arc: break
		var a := pos+X.rotated(Y,k*TAU/36.0)*radius
		var b := pos+X.rotated(Y,(k+.89)*TAU/36.0)*radius
		_beam(a,b,width,tint)

func _spot(i: int) -> Vector3:
	var cell: Vector2i = Watch.Crossings.TARGETS[i]
	return Vector3(cell.x,.155,cell.y)

func _forecast(w: Dictionary, progress: float) -> void:
	var index: int = w.order[w.phase]
	var previous := Watch.flight(w.stop,index,progress)
	for step in range(1,25):
		var u := lerpf(progress,1.0,step/24.0)
		var next := Watch.flight(w.stop,index,u)
		if next.distance_squared_to(previous)>.0001:
			var tint := LILAC if w.stop==1 else GOLD
			_beam(previous,previous.lerp(next,.58),.024,Color(tint,.78))
		previous = next

func sync(s: State,reduced: bool) -> void:
	var w := Watch.frame_for(s)
	if w.is_empty():
		if visible:
			hide()
			_stamp.clear()
		return
	if _drone==null: _build()
	show()
	var age: float = s.elapsed-w.since
	var ready := Watch.in_reach(s)
	var near_vale := s.pos.distance_squared_to(Vector2.ZERO)<.69
	var key := [s.get_instance_id(),w.stop,w.phase,w.since,w.retreat,w.alert,reduced,floori(age*30),ready,near_vale]
	if _stamp==key: return
	_stamp=key
	_mesh.clear_surfaces()
	_open=false
	var t := 0.0 if reduced else age
	var pulse := .5+.5*cos(t*6.0)
	_watcher.visible = not near_vale
	_watcher.pose(t,0.0,"guard" if w.phase<3 else "idle",0.0)
	_shield.rotation.y = t*.47
	var locked: int = w.order.find(w.emitter) if w.retreat else w.phase
	for i in _sectors.size():
		_sectors[i].visible = i<locked
	_ring(CREW+Y*.075,.89,.035,1,ICE)
	_drone.visible = w.phase<3 and (w.phase==0 or age>.41)
	_pad.visible = w.phase<3
	if _pad.visible:
		var node := _spot(w.order[w.phase])
		_pad.position = node
		_pad.rotation.y = t*.4
		_watcher.rotation.y = atan2(node.x,node.z)
		var pad_tint := ICE if ready else ROSE if w.alert else GOLD
		var countdown := clampf(1.0-age/w.span,0,1)
		_ring(node,1.15,.027,1.0,Color(ICE,.5))
		_ring(node,1.32,.051,countdown,pad_tint)
		if ready:
			# A raised check stays legible even when the player covers the pad.
			var mark := node+Y*2.28
			var across := (X-Z).normalized()
			_beam(mark-across*.31,mark-Y*.24,.058,ICE)
			_beam(mark-Y*.24,mark+across*.44+Y*.35,.058,ICE)
		if _drone.visible:
			_forecast(w,.55 if reduced else 1.0-countdown)
			var at := Watch.probe(w,s.elapsed,reduced)
			_drone.position = at
			_drone.rotation = Vector3(-.43-.12*pulse,.73+.13*cos(.65*t),.025)
			_petals.visible = w.stop==1
			_rings.visible = w.stop==2
			_petals.rotation.z = t*1.24
			_rings.rotation.z = .46-t*1.51
			for i in 8:
				var u := i/8.0
				_beam(at.lerp(node,u),at.lerp(node,u+.075),.017 if not w.alert else .03,ROSE)
			if w.alert:
				var lock := 1.0 if reduced else clampf(1.0-(w.since+w.span-s.elapsed)/Watch.WARNING,0,1)
				var intercept := CREW+Y*1.6+(at-CREW).slide(Y).normalized()*.5
				_beam(at,at.lerp(intercept,lock),.018,Color(ROSE,.76))
			_ring(Vector3(at.x,.09,at.z),.42+pulse*.12,.016,1.0,ROSE)
	if w.emitter>=0 and s.elapsed-w.pulse < Watch.FLASH:
		var u := clampf((s.elapsed-w.pulse)/Watch.FLASH,0,1)
		if reduced: u=.55
		var contact: Vector3 = Watch.flight(w.stop,w.emitter,.55) if reduced else w.hit
		var ray := ROSE if w.retreat else ICE
		var start := CREW+Y*1.58 if w.retreat else _spot(w.emitter)+Y*.75
		_beam(start,contact,.09*(1-u),ray)
		if not w.retreat and u>0:
			var end := CREW+Y*.62
			_beam(start.lerp(end,maxf(0,u-.32)),start.lerp(end,u),.055,ICE)
		var base := CREW+Y*.105 if w.retreat else start-Y*.74
		_ring(base,.5+u*1.28,.069*(1-u),1,ray)
		if not reduced:
			for i in 16:
				var direction := X.rotated(Y,i*2.39996)+Y*(sin(i*7.0)*.8+.27)
				var p := contact+direction*(u*1.31)-Y*u*u*.58
				_beam(p,p+direction*(.36*(1-u)),.033*(1-u),GOLD if i%3==0 else ray)
	if _open:
		_mesh.surface_end()
