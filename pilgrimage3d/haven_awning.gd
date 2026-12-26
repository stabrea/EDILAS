extends Node3D
## Tensioned, waxed canvas on the existing bench, lamp and stonework.
## The rain schedule and the drawn material use the same measurements.
const Shelter=preload("res://community/rain_shelter.gd")
const State=preload("res://core/state.gd")
const Batch=preload("res://pilgrimage3d/prop_batch.gd")
const WALNUT:=Color("553429")
const BRONZE:=Color("b38149")
const LINEN:=Color("d4b98b")
const RIDGE:=Shelter.RIDGE_HEIGHT
const EAVE:=Shelter.EAVE_HEIGHT
static var _mesh:Array[ArrayMesh]=[]
var roofs:Array[MeshInstance3D]=[]

static func _cloth(spec:Array)->ArrayMesh:
	var m:=Batch.new()
	var rect:Rect2=spec[0]
	var middle:=rect.get_center()
	var tint:=Color(spec[2])
	var half:=rect.size.y*.5
	var lean:=atan2(RIDGE-EAVE,half)
	var span:=Vector2(half,RIDGE-EAVE).length()
	var panels:=ceili(rect.size.x/.41)
	var width:=rect.size.x/panels
	for side:float in [-1.,1.]:
		var edge:=middle.y+half*side
		var angle:=Vector3(side*lean,0,0)
		var rail:=Vector3(middle.x,EAVE-.034,edge)
		m.box(rail,Vector3(rect.size.x+.055,.066,.064),WALNUT)
		for j in panels:
			var x:=rect.position.x+width*(j+.5)
			var dye:=LINEN if j in [1,panels-2] else tint.lightened(.046*(j%2))
			var p:=Vector3(x,(RIDGE+EAVE)*.5,middle.y+side*half*.5)
			m.box(p,Vector3(width+.003,.026,span+.018),dye,angle)
			# Double stitched valance with a short drop to shed runoff.
			m.box(Vector3(x,EAVE-.083,edge+side*.022),Vector3(width,.157,.039),dye)
			m.box(Vector3(x,EAVE-.136,edge+side*.043),Vector3(width,.016,.009),BRONZE)
		for edge_x:float in [rect.position.x+.04,rect.end.x-.04]:
			var brace:=Vector3(edge_x,(RIDGE+EAVE)*.5-.052,middle.y+side*half*.5)
			m.box(brace,Vector3(.068,.069,span+.035),WALNUT,angle)
	var peak:=Vector3(middle.x,RIDGE-.046,middle.y)
	m.box(peak,Vector3(rect.size.x+.12,.095,.089),WALNUT)
	for foot:Vector2 in spec[1]:
		var base:=Vector3(foot.x,.018,foot.y)
		var top:=base+Vector3.UP*2.265
		m.tube(base,top,.060,.041,WALNUT,8)
		for height:float in [.14,1.76,2.21]:
			var ring:=base+Vector3.UP*height
			m.tube(ring,ring+Vector3.UP*.052,.068,.068,BRONZE,8)
		var x:=clampf(foot.x,rect.position.x+.04,rect.end.x-.04)
		var end:=Vector3(x,peak.y,peak.z)
		m.tube(top,end,.044,.034,WALNUT,7)
		m.tube(top-Vector3.UP*.35,top.lerp(end,.60),.033,.028,WALNUT,6)
		for sign_z:float in [-1.,1.]:
			m.tube(top,Vector3(x,EAVE-.034,middle.y+half*sign_z),.015,.013,LINEN,5)
	return m.timber.finish()

func build(s:State)->void:
	if not roofs.is_empty() or not Shelter.active(s):return
	for i in Shelter.COVERS.size():
		if _mesh.size()<=i:_mesh.append(_cloth(Shelter.COVERS[i]))
		var beam:=MeshInstance3D.new()
		beam.name="Canvas"+str(i)
		beam.mesh=_mesh[i]
		add_child(beam)
		roofs.append(beam)

func sync(s:State,camera:Camera3D=null)->void:
	visible=s.mode=="field" and Shelter.active(s)
	if not visible:return
	build(s)
	# The compatibility renderer ignores per-instance transparency. Sweep
	# the viewing segment through the whole fabric and rafter volume. Each
	# canopy still shades its occupants when cut away from the player view.
	var eye:=Vector3(s.pos.x,1.38,s.pos.y)
	var lens:=camera.position if camera else eye
	for i in roofs.size():
		var panel:=roofs[i]
		var was_cut:=panel.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		var margin:=.38 if was_cut else .21
		var r:Rect2=Shelter.COVERS[i][0].grow(margin)
		var low:=EAVE-.33-(.12 if was_cut else 0.)
		var volume:=AABB(Vector3(r.position.x,low,r.position.y),Vector3(r.size.x,RIDGE+.22-low,r.size.y))
		var cut:=camera!=null and lens.y>low and (volume.has_point(lens) or volume.intersects_segment(eye,lens)!=null)
		if was_cut!=cut:
			panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if cut else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
