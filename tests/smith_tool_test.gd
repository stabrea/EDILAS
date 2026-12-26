extends SceneTree
## Verify the actual face vertices, not just the rig's target.
const Figure = preload("res://pilgrimage3d/figures.gd")
const Jobs = preload("res://pilgrimage3d/job_actions.gd")
const ForgeTrade = preload("res://community/forge_trade.gd")
const Session = preload("res://core/session.gd")
const Cast = preload("res://pilgrimage3d/ensemble.gd")
const Field = preload("res://view/field.gd")
var checks := 0
var failures := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures<10:printerr("FAIL ",what)

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var actor:=Figure.new()
	root.add_child(actor)
	actor.configure("garrett",false,"",true)
	var free_hand: Mesh = actor._joints.wrist_r.mesh
	var face:Array[Vector3] = []
	for id in ["hammer","bracer","gauntlet","anvil","tongs"]:
		var mesh := Jobs.Tools.mesh(id)
		var a := mesh.surface_get_arrays(0)
		var triangles := mesh.surface_get_array_index_len(0)/3
		print(id," ",triangles)
		check(mesh==Jobs.Tools.mesh(id) and mesh.get_surface_count()==1 and triangles<=720,"shared geometry "+id)
		check(a[Mesh.ARRAY_TEX_UV].size()==a[Mesh.ARRAY_VERTEX].size(),"per vertex material "+id)
		for v:Vector3 in a[Mesh.ARRAY_VERTEX]:
			check(v.is_finite(),"finite "+id)
			if id=="hammer" and is_equal_approx(v.z,Jobs.HEAD.z):face.append(v)
	check(face.size()>=8,"dressed face")
	var worst:=0.
	var contacts:=0
	var prev:=0
	for i in 1801:
		var t:=float(i)/60.
		actor.pose(t,0.,"idle",0.)
		actor.occupation("smith",t,false)
		var smith:=actor.work.smith
		var hammer:=actor.work._tools.hammer
		var grip:Vector3 = actor._joints.wrist_r.global_transform*Figure.GRIP
		var held:=t<=12.79 or t>=29.32
		check(smith.glove.visible==held and (actor._joints.wrist_r.mesh==free_hand)!=held,"tool release")
		if held:
			check(grip.distance_to(smith.glove.global_position)<.003,"wrist at handle")
			check(smith.glove.basis.y.dot(hammer.basis.y)>.9999,"fingers follow shaft")
		if smith.blows>prev:
			contacts+=1
			for point:Vector3 in face:
				var at:=hammer.transform*point
				worst=maxf(worst,absf(at.y-Jobs.STRIKE.y))
			check(hammer.basis.z.dot(Vector3.DOWN)>.99999,"square contact")
		prev=smith.blows
		if i==900:
			var rest := INF
			var butt := INF
			for vertex:Vector3 in hammer.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var at:=hammer.transform*vertex
				if vertex.y>.25:rest=minf(rest,at.y)
				if vertex.y<-.05:butt=minf(butt,at.y)
			print("Rest face / butt ",rest," ",butt)
			check(absf(rest-.815)<.002 and absf(butt-.815)<.002,"rest at bench")
	check(contacts==9 and worst<.001,"nine flat contacts")
	actor.occupation("",0.,false)
	check(actor._joints.wrist_r.mesh==free_hand,"ordinary hands on break")
	actor.free()
	var game:=Session.new()
	var field:=Field.new()
	var cast:=Cast.new()
	game.begin(1,1927,1)
	root.add_child(cast)
	field._world=game.world
	var s:=game.s
	s.elapsed=0.1
	ForgeTrade.tick(s,.1)
	cast.sync(field,s,.1,false,{})
	var tray:MeshInstance3D=cast._bodies.garrett.actor.work.smith.completed
	check(not tray.visible,"empty tray")
	s.elapsed=24.1
	ForgeTrade.tick(s,24.)
	cast.sync(field,s,.1,false,{})
	check(tray.visible,"laid out for sale")
	s.flags[ForgeTrade.KEY].stock=0
	cast.sync(field,s,.1,false,{})
	check(not tray.visible,"removed after sale")
	cast.free()
	field.free()
	await process_frame
	print("Smith tool ",checks," checks, ",failures," failures. Worst face gap ",worst)
	quit(1 if failures else 0)
