extends SceneTree
## Verify the actual vertex targets and independent, time-driven faces.
const Motion = preload("res://pilgrimage3d/face_motion.gd")
const Face = preload("res://pilgrimage3d/hero_face.gd")
const Builder = preload("res://pilgrimage3d/hero_mesh.gd")
const Appearance = preload("res://actors/appearance.gd")
const HeroExpression = preload("res://pilgrimage3d/hero_expression.gd")
const Figure = preload("res://pilgrimage3d/figures.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL living face ",label)

func _initialize() -> void:
	run.call_deferred()

func weights(head: MeshInstance3D) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	for i in head.get_blend_shape_count():
		values.append(head.get_blend_shape_value(i))
	return values

func sculpt(look: Dictionary,detail: bool) -> void:
	var g := Builder.new()
	g.paint(look,Appearance.SWATCHES.skin[look.skin],Appearance.SWATCHES.color[look.color])
	var parts := []
	var marks := {}
	Face.build(g,look,detail,32,parts,marks)
	var mesh := Motion.bake(g.finish(),marks)
	var rest: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var tones: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var shapes := mesh.surface_get_blend_shape_arrays(0)
	check(mesh.get_surface_count()==1 and shapes.size()==6,"single surface with six keys")
	var blink: PackedVector3Array = shapes[0][Mesh.ARRAY_VERTEX]
	var across: PackedVector3Array = shapes[2][Mesh.ARRAY_VERTEX]
	var up: PackedVector3Array = shapes[3][Mesh.ARRAY_VERTEX]
	var jaw: PackedVector3Array = shapes[4][Mesh.ARRAY_VERTEX]
	var brow: PackedVector3Array = shapes[5][Mesh.ARRAY_VERTEX]
	for offset: int in [0,6]:
		var pupil: int = parts[offset+2]+(42 if detail else 16)
		check(tones[pupil].get_luminance()<.16,"dark pupil even in hood")
		check(across[pupil].x-rest[pupil].x>.005 and up[pupil].y-rest[pupil].y>.002,"pupil tracks both axes")
		check(blink[pupil].z<rest[pupil].z-.004,"pupil recedes under eyelid")
		check(brow[parts[offset+3]].y-rest[parts[offset+3]].y>.006,"brow lifts independently")
		var sealed := true
		for i in range(parts[offset],parts[offset+1],2):
			sealed = sealed and absf(blink[i].y-blink[i+1].y)<.0001
		check(sealed,"upper and lower lids meet")
	var lip: int = parts[12]+(12 if detail else 4)*Motion.LIP_ROWS
	check(jaw[lip+2].y-jaw[lip+6].y>.014,"bite opens mouth")
	check(jaw[lip+2].y>-.094 and jaw[lip+6].y<-.094,"food target within bite")
	check(rest[0].y-jaw[0].y>.01 and rest[0].z>jaw[0].z,"chin rolls back")
	check(jaw[-1]==rest[-1],"hood or hair pinned")

func run() -> void:
	quit(1)
	for detail: bool in [false,true]:
		for index in Appearance.PRESETS.size():
			sculpt(Appearance.preset(index),detail)
	var head := MeshInstance3D.new()
	root.add_child(head)
	var expression := HeroExpression.new()
	expression.rebuild(head,Builder.new(),Appearance.preset(0),true,23)
	head.rotation.y = .8
	var mesh := head.mesh
	for side: float in [-1.,1.]:
		expression.focus(head.to_global(Vector3(side,.35,2.)))
		expression.pose(head,.5,"idle",false,true)
		check(head.get_blend_shape_value(2)*side>.65 and head.get_blend_shape_value(3)>.24,"world target in rotated head")
	expression.focus()
	for progress: float in [0.,.38,.47,1.]:
		expression.wake(progress)
		expression.pose(head,.5,"idle",false,true)
		var closed := head.get_blend_shape_value(0)
		check(closed>.69 if progress==0. or progress==.47 else closed<.06,"wake flutter "+str(progress))
	expression.pose(head,.5,"eat",false,true,.42,false,.89)
	check(is_equal_approx(head.get_blend_shape_value(4),.89),"food-specific jaw timing")
	expression.pose(head,.5,"hit",false,true,.26)
	check(head.get_blend_shape_value(0)>.9 and head.get_blend_shape_value(5)<-.5,"flinch")
	expression.pose(head,.5,"idle",true,true)
	check(weights(head)==PackedFloat32Array([0.,0.,0.,0.,0.,0.]),"reduced motion")
	check(head.mesh==mesh,"expressions keep one mesh")
	head.free()
	var a := Figure.new()
	var b := Figure.new()
	root.add_child(a)
	root.add_child(b)
	a.configure("patron0",false)
	b.configure("patron0",false)
	a.pose(3.64-a._offset,0.,"eat",.48)
	b.pose(2.-b._offset,0.,"sit",0.)
	check(a._head.mesh==b._head.mesh and a._head.get_blend_shape_count()==6,"residents share rig")
	check(a._head.get_blend_shape_value(0)>.99 and b._head.get_blend_shape_value(0)==0.,"independent resident eyes")
	check(a._head.get_blend_shape_value(4)>.9 and b._head.get_blend_shape_value(4)==0.,"independent bite")
	var held := weights(a._head)
	a.pose(3.64-a._offset,0.,"eat",.48)
	check(weights(a._head)==held,"paused frame has no drift")
	a.pose(2.-a._offset,0.,"eat",.67)
	var cycle := a._head.get_blend_shape_value(4)
	a.pose(2.-a._offset,0.,"eat",.75)
	check(absf(cycle-a._head.get_blend_shape_value(4))>.1,"chewing follows bite")
	a.free()
	b.free()
	print("Living faces ",checks," checks, ",failures," failures")
	quit(int(failures>0))
