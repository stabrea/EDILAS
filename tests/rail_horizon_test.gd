extends SceneTree
## Test the actual baked districts in the same units as the walking avatar.
const Skyline=preload("res://pilgrimage3d/skyline.gd")
const Market=preload("res://pilgrimage3d/rainmarket.gd")
const State=preload("res://core/state.gd")
var checks:=0
var problems:=0

func expect(value:bool,what:String)->void:
	checks+=1
	if not value:
		problems+=1
		if problems<=12:printerr("FAIL district ",what)

func _initialize()->void:
	inspect.call_deferred()

func inspect()->void:
	for harbor:bool in [false,true]:
		var scene:Node3D=Market.new() if harbor else Skyline.new()
		root.add_child(scene)
		var zone:NodePath=^"FarBank/Lights" if harbor else ^"Below/Lights"
		var horizon:=scene.get_node(zone) as MeshInstance3D
		var mesh:=horizon.mesh
		var material:=horizon.material_override as ShaderMaterial
		var arr:=mesh.surface_get_arrays(0)
		var vertices:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
		var color:PackedColorArray=arr[Mesh.ARRAY_COLOR]
		var normals:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
		var dirs:Dictionary={}
		var cuts:=0
		var east:=false
		var north:=false
		var west:=false
		var south:=false
		for i in vertices.size():
			var p:=vertices[i]
			if p.y>.052 and absf(p.x)<6.24 and absf(p.z)<4.24:cuts+=1
			if not harbor and p.y>-.05 and p.y<.05:
				east=east or p.x>12 and absf(p.z)<3
				west=west or p.x< -12 and absf(p.z)<3
				south=south or p.z>17.6 and absf(p.x)<3
			if harbor and p.y>-.05 and p.y<.05:
				south=south or (p.z>16.5 and absf(p.x)<3)
				east=east or (p.x>10.8 and p.x<12 and absf(p.z)<2)
			if p.y>2.0 and color[i].a<.35:
				var arc:=floori(fposmod(atan2(p.x,p.z),TAU)*24.0/TAU)
				dirs[arc]=true
				north=north or p.z < -26.
		expect(cuts==0,"streets respect walkable area")
		expect(dirs.size()==24 and north,"rooflines in all 24 viewing sectors")
		expect(east and south and (harbor or west),"walkways beyond former deck")
		expect(horizon.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"distant batch has no shadow pass")
		expect(material and material.get_shader_parameter("harbor")==harbor,"specific district palette")
		var other:Node3D=Market.new() if harbor else Skyline.new()
		root.add_child(other)
		var replica:=other.get_node(zone) as MeshInstance3D
		expect(mesh==replica.mesh and material!=replica.material_override,"shared city, separate clocks")
		var s:=State.new()
		s.mode="room"
		s.place="rainmarket" if harbor else "skyline"
		s.minute=720
		s.elapsed=3.
		scene.call("sync",s,false)
		expect(material.get_shader_parameter("seconds")==3.,"city clock")
		var glow:float=material.get_shader_parameter("evening")
		s.minute=1215
		scene.call("sync",s,true)
		expect(material.get_shader_parameter("seconds")==0.,"traffic freezes with reduced motion")
		expect(material.get_shader_parameter("evening")>glow,"evening light")
		expect(normals.size()==vertices.size(),"all surface normals present")
		print(s.place," streets ",mesh.surface_get_array_index_len(0)/3," tris, ",dirs.size()," viewing sectors")
		scene.free()
		other.free()
	print("Horizon ",checks," checks, ",problems," failures")
	quit(int(problems!=0))
