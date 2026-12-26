extends RefCounted
## Mirror the clinic ledger on the free wrist. Treatment doesn't add a
## second health bar or affect movement, reach, stamina or attack timing.
const Clinic = preload("res://community/clinic.gd")
const Water = preload("res://journey/waterworks.gd")
const State = preload("res://core/state.gd")
const Hero = preload("res://pilgrimage3d/hero.gd")
const G = preload("res://pilgrimage3d/hero_mesh.gd")
const LINEN := Color("f2e5bb")
const INDIGO := Color("295459")
var _support := 0.0
var _owner := 0
var _wrap: MeshInstance3D
var _star: MeshInstance3D
var _shapes := {}

func sync(hero: Hero, s: State, dt: float, quiet: bool, free: bool) -> void:
	var sprain := false
	var bound := false
	var reed := false
	if s.flags.has(Clinic.KEY) and s.mode!="arena" and Clinic._active(s):
		var record := Clinic._data(s)
		if not record.is_empty():
			sprain = record.sprain==s.day
			reed = record.reed==s.day
			bound = record.get("dressed") is int and record.dressed==s.day
	if _owner!=s.get_instance_id():
		_owner=s.get_instance_id()
		_support=0.0
	if bound:
		_wrap=_attach(hero,false)
	elif is_instance_valid(_wrap):
		_wrap.hide()
	if reed:
		_star=_attach(hero,true)
		_star.scale=Vector3.ONE*(1.0 if quiet else 1.0+0.062*sin(s.elapsed*3.2))
	elif is_instance_valid(_star):
		_star.hide()
	if not sprain and _support<=0.0:return
	# No one else owns this pose. A pail, climbing, rolling, a meal and
	# weapon actions always get both arms back immediately.
	if not free or not hero._travel or hero._threat or (s.flags.has(Water.LEDGER) and Water.stage(s)==Water.CARRY):
		_support=0.0
		return
	var target := 1.0 if sprain else 0.0
	_support=target if quiet else move_toward(_support,target,clampf(dt,0.,.1)*3.6)
	var weight := smoothstep(0.,1.,_support)
	var upper := hero._shoulders[1]
	var elbow := hero._elbows[1]
	var hand := hero._hands[1]
	# Bend the elbow across the torso. Preserve a fraction of the driven
	# arm swing while keeping the wrist nearly neutral.
	upper.basis=upper.basis.slerp(Basis.from_euler(Vector3(-.15,-.79,.26)),weight*.95)
	elbow.basis=elbow.basis.slerp(Basis.from_euler(Vector3(-1.62,0.,-.05)),weight)
	hand.basis=hand.basis.slerp(Basis.from_euler(Vector3(.02,.11,0.)),weight)

func _attach(hero: Hero, star: bool) -> MeshInstance3D:
	# Wardrobe and LOD changes rebuild the arm sockets. Meshes are lazy,
	# bounded to one garment and one parasite per level and sleeve.
	var node := _star if star else _wrap
	if not is_instance_valid(node):
		node=MeshInstance3D.new()
		node.name="Reedlight" if star else "FieldDressing"
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hero._elbows[1].add_child(node)
		var bare:=hero._geo.sleepwear
		var key:=int(star)*4+int(bare)*2+int(hero._detailed)
		if not _shapes.has(key):
			_shapes[key]=_reedlight(hero._detailed) if star else _dressing(bare,hero._detailed)
		node.mesh=_shapes[key]
		if star:
			node.position=Vector3(.059 if bare else .067,-.103,-.032)
			node.rotation.y=.46
	node.show()
	return node

# Stagger the laps so the cloth follows the taper of the existing bracer.
# The short diagonal tuck and pin sit on the outside of the forearm.
static func _dressing(bare: bool, detail: bool) -> ArrayMesh:
	var g:=G.new()
	g.finish_type=G.WOOL
	var n:=16 if detail else 8
	var radius:=.043 if bare else .052
	var slope:=.19 if bare else .15
	for i in 4:
		var y:float=-.249+.023*i
		var r:float=radius+slope*(y+.249)
		var cloth:=LINEN.darkened(.12*(i%2))
		if detail:
			g.loft([[y,r,r*1.10,0,0],[y+.003,r+.003,(r+.003)*1.10,0,0],
				[y+.021,r+.006,(r+.006)*1.10,0,0],[y+.025,r+.004,(r+.004)*1.10,0,0]],
				cloth,n,false)
		else:
			g.loft([[y,r+.004,(r+.004)*1.10,0,0],[y+.025,r+.009,(r+.009)*1.10,0,0]],cloth,n,false)
	var seam:Array[Vector3]=[]
	for i in n+1:
		var a:=float(i)*TAU/n
		var y:float=-.230+.059*float(i)/n
		var r:float=radius+slope*(y+.249)+(.006 if detail else .007)
		seam.append(Vector3(r*cos(a),y,-r*1.10*sin(a)))
	if detail:
		g.tube(seam,[.0026],INDIGO,4)
	else:
		var dy:=Vector3.UP*.003
		for i in n:
			g.quad(seam[i]-dy,seam[i]+dy,seam[i+1]+dy,seam[i+1]-dy,INDIGO)
	var pin:=Vector3(radius+.015,-.191,-.010)
	g.ell(pin,Vector3(.007,.015,.012),INDIGO,Vector3(.52,0,0),6 if detail else 4)
	if detail:
		g.ell(pin+Vector3.RIGHT*.006,Vector3(.004,.006,.006),g.gold,Vector3.ZERO,6)
	return g.finish()

static func _reedlight(detail: bool) -> ArrayMesh:
	var g:=G.new()
	# A blue star clings to the sleeve as in Cor's clinic case. Anchor the
	# breathing motion at the root, with no flashing light or particles.
	g.finish_type=G.GLASS
	var glow:=Color("91fff8")
	for i in 5:
		var a:float=TAU*i/5.
		var out:=Vector3(0,cos(a),sin(a))
		var side:=Vector3.RIGHT.cross(out)
		var tip:=out*.026+side*.007-Vector3.RIGHT*.004
		if detail:
			g.tube([Vector3.ZERO,out*.016+Vector3.RIGHT*.005,tip],[.008,.005,.0015],Color("37c1de"),4)
		else:
			g.tri(Vector3.RIGHT*.005-side*.011,Vector3.RIGHT*.005+side*.011,tip,Color("37c1de"))
	g.ell(Vector3(.006,0,0),Vector3(.011,.013,.013),glow,Vector3.ZERO,10 if detail else 4)
	return g.finish()
