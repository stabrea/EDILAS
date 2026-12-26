extends SceneTree
## Foot contacts must remain at ground height even when the barrel rises.
const Hen = preload("res://pilgrimage3d/coop_hen.gd")
const Stable = preload("res://pilgrimage3d/stable.gd")
var failures:=0
var checks:=0

func verify(ok:bool, label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<10:printerr("FAIL Valehart ",label)

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var actor:=Stable.Valehart.new()
	root.add_child(actor)
	for coat:int in 3:
		actor.configure(coat)
		var tris:=0
		for part:Node in actor.find_children("*","MeshInstance3D",true,false):
			var body:=part as MeshInstance3D
			var mesh:=body.mesh
			verify(mesh.get_surface_count()==1,"joint surface")
			tris+=mesh.surface_get_array_index_len(0)/3
			var data:=mesh.surface_get_arrays(0)
			var finite:=true
			for vertex:Vector3 in data[Mesh.ARRAY_VERTEX]:
				if not vertex.is_finite():finite=false
			for normal:Vector3 in data[Mesh.ARRAY_NORMAL]:
				if not normal.is_finite():finite=false
			verify(finite,"mesh bounds")
		verify(tris<4600,"triangle count "+str(tris))
		print("Coat ",coat,", triangles ",tris)
		verify(actor._feet.size()==4 and actor._upper.size()==4 and actor._lower.size()==4,"four chains after coat change")
		verify(actor._crown.get_parent()==actor._face,"antlers move with skull")
		for action:String in ["idle","walk","ride"]:
			var worst:=INF
			var peak:float=0
			var height:=0.0
			for frame:int in 240:
				actor.pose(frame/60.0,1.0,action)
				var planted:=0
				for hoof:MeshInstance3D in actor._feet:
					var bottom:=hoof.global_transform*(Vector3.DOWN*.087)
					verify(bottom.is_finite() and hoof.global_transform.is_finite(),"foot transform")
					if absf(bottom.y)<.0002:planted+=1
					peak=maxf(peak,bottom.y)
					worst=minf(worst,bottom.y)
				height=maxf(height,actor.seat.y)
				verify(planted>=2,"weight support "+action)
			verify((peak>.09 if action!="idle" else peak<.0002) and worst>-.0002,"lift bounds "+action+" "+str([peak,worst]))
			verify(height<1.21,"seat stays with torso")
		var lowest:=INF
		var highest:=0.0
		for frame:int in 280:
			actor.pose(4+frame/60.0,0,"graze")
			if frame>90:
				var tip:=actor._face.global_transform*Vector3(0,-.193,.443)
				highest=maxf(highest,tip.y)
				lowest=minf(lowest,tip.y)
		print("Muzzle height while grazing ",lowest," to ",highest)
		verify(lowest>=0 and highest<.15,"grazing remains near the ground")
	actor.free()
	_nest()
	print("Valehart ",checks," checks, ",failures," failures")
	quit(int(failures>0))


func _nest()->void:
	var state:=preload("res://core/state.gd").new()
	var cell:=Vector2i(3,17)
	state.blocks[cell]=["coop"]
	state.craft.hens={cell:{"eggs":2,"fed":false}}
	var old:ArrayMesh
	for fed:bool in [false,true]:
		state.craft.hens[cell].fed=fed
		state.flags.reduced=fed
		var coop:=preload("res://pilgrimage3d/blockart.gd").make(state,cell)
		root.add_child(coop)
		var hen:=coop.get_node("Coop/Hen")
		var fixture:=coop.get_node("Coop").get_child(0) as MeshInstance3D
		verify(hen!=null and hen.is_processing()!=fed,"reduced motion")
		if hen:
			var animal:=hen as Hen
			animal.pose(.54-animal._phase)
			var beak:=animal.transform*Vector3(0,.069,.16)
			verify(absf(beak.y-.43)<.025 and absf(beak.z-.24)<.05,"beak meets straw")
			animal.pose(2.4-animal._phase)
			verify((animal.transform*Vector3(0,.069,.16)).y>.57,"looking up")
		if fed:
			verify(old!=fixture.mesh,"feed state changes cached nest")
		else:
			old=fixture.mesh
		verify(state.craft.hens[cell].eggs==2 and state.craft.hens[cell].fed==fed,"render preserves nest")
		coop.free()
