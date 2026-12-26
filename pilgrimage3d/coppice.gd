extends RefCounted
## One shared mesh. A split stake, two turns of twine and a cloth knot
## keep the young shoot legible against bark, grass and snow.
const Ink = preload("res://pilgrimage3d/figure_mesh.gd")
const Grove = preload("res://community/coppice.gd")
const State = preload("res://core/state.gd")
static var _mesh: ArrayMesh
var planted: Dictionary[Vector2i,MeshInstance3D] = {}

static func model() -> ArrayMesh:
	if _mesh:return _mesh
	var m:=Ink.new()
	var pole:=Vector3(.246,0,.071)
	m.rod(pole,pole+Vector3.UP*.93,.032,.022,"925133",6)
	m.rod(pole+Vector3.UP*.914,pole+Vector3.UP*.94,.022,.018,"ebb16f",6)
	var foot:=Vector3(.186,.125,.095)
	var tie:=Vector3(.187,.684,.071)
	var tip:=Vector3(.128,1.15,.054)
	m.tube([foot,Vector3(.152,.453,.145),tie,Vector3(.162,.936,.096),tip],[.032,.022,.016,.011,.004],Color("#667634"),6)
	for lift: float in [-.019,.019]:
		m.ring(Vector3(.214,.682+lift,.071),Vector2(.062,.039),.012,"eec37c",Vector3(PI*.5,0,0))
	m.tube([tie+Vector3(.019,0,.035),tie+Vector3(.129,-.067,.116),tie+Vector3(.205,-.158,.093)],[.032,.028,.004],Color("#ba392d"),5)
	for i in 8:
		var start:=tip.lerp(tie,.10*i)
		var angle:=2.4*i
		var side:=Vector3(cos(angle),0,sin(angle))
		var end:=start+side*(.134+.017*i)+Vector3.UP*(.116-.017*i)
		var middle:=start.lerp(end,.48)+Vector3.UP*.055
		var span:=side.cross(Vector3.UP)*(.049+.005*i)
		m.tri(start,middle+span,end,Color("#b3dc4a"))
		m.tri(start,end,middle-span,Color("#739c39"))
		m.rod(start,middle,.007,.003,"e1e686",3)
	_mesh=m.finish()
	return _mesh

func sync(s: State, objects: Dictionary, parent: Node3D, quiet: bool) -> void:
	if planted.is_empty() and not s.flags.has(Grove.KEY):return
	var r:=Grove.read(s)
	var shoots: Dictionary=r.get("shoots",{})
	for p: Vector2i in planted.keys():
		if s.mode!="field" or not shoots.has(p) or not objects.has(p) or int(s.depleted.get(p,0))<=s.day:
			planted[p].queue_free()
			planted.erase(p)
	if s.mode!="field":return
	for p: Vector2i in shoots:
		if not objects.has(p) or int(s.depleted.get(p,0))<=s.day:continue
		var node: MeshInstance3D=planted.get(p)
		if not node:
			node=MeshInstance3D.new()
			node.name="TiedShoot"
			node.mesh=model()
			node.position=Vector3(p.x,0,p.y)
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(node)
			planted[p]=node
		node.visible=objects[p].anchor.get("kind","")=="stump"
		node.rotation.z=0.0 if quiet else .027*sin(2.64*s.elapsed+p.x)
