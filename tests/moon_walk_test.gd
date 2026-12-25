extends "res://tests/crossings_test.gd"
## Use the normal menu, movement, station and checkpoint handlers in a QA record.
const Echo = preload("res://world/moon_walk.gd")
const Basin = preload("res://pilgrimage3d/moon_walk.gd")
const State = preload("res://core/state.gd")
const Science = preload("res://community/science.gd")

func _travel(place:String) -> void:
	g._open("root:pause")
	expect(click_choice("go:root:wayglass"),"open Wayglass")
	await settle()
	g.wayglass.rows[0].pressed.emit()
	expect(click_choice("do:cross:"+place) and g.s.place==place,"cross to "+place)

func _station(id:String) -> String:
	var anchor:=g.session.world.lookup(id)
	expect(not anchor.is_empty(),"anchor "+id)
	if anchor.is_empty():return ""
	var p:=Vector2(anchor.p)+Vector2.DOWN
	expect(walk(Vector2(g.s.pos.x,1)) and walk(Vector2(p.x,1)) and walk(p),"reach "+id)
	g._render(.016)
	interact(id)
	var page:="science:lab" if id=="research_lab" else "expedition:"+id
	expect(not g.stack.is_empty() and g.stack.back()==page,"open "+id)
	return "site:%s:%d:"%[id,g.s.day]

func _leave() -> void:
	expect(walk(Vector2(g.s.pos.x,1)) and walk(Vector2(0,1)) and walk(Vector2(0,3)),"reach exit")
	interact("exit")
	g._render(.016)

func _landing_guards() -> void:
	var sim:=Game.Session.new()
	sim.begin(1,1927,1)
	expect(sim.cross("starport"),"check lander access")
	sim.s.pos=Vector2(4,-1)
	sim.s.flags.sky_destination=2
	expect(not sim.land_on_lys(),"no landing from Orison")
	sim.s.flags.sky_destination=1
	sim.s.pos=Vector2(-4,-1)
	expect(not sim.land_on_lys(),"no remote landing")
	expect(Game.Session.Watch.start(sim.s),"start Skywatch")
	sim.s.pos=Vector2(4,-1)
	expect(not sim.land_on_lys() and sim.s.place=="starport","finish Skywatch before landing")

func _art(s:State) -> void:
	var basin:=Basin.new()
	var parts:=basin.find_children("*","MeshInstance3D",true,false)
	var triangles:=0
	for part:MeshInstance3D in parts:
		for index:int in part.mesh.get_surface_count():
			var data:=part.mesh.surface_get_arrays(index)
			var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
			var count:int=points.size() if data[Mesh.ARRAY_INDEX]==null else data[Mesh.ARRAY_INDEX].size()
			triangles+=floori(count/3.0)
			expect(count>0 and count%3==0,"triangle data")
			for point:Vector3 in points:
				if not point.is_finite():
					expect(false,"finite vertices")
					break
	print("Echo Basin ",triangles," triangles, ",parts.size()," meshes")
	expect(triangles>0 and triangles<=24000 and parts.size()<=20,"mobile mesh budget")
	var wing:=basin.get_node("Veilwing") as Node3D
	var left:=wing.get_node("Left") as Node3D
	var right:=wing.get_node("Right") as Node3D
	var young:=basin.get_node("Fledglings") as Node3D
	var lights:=basin.get_node("Beacons") as Node3D
	for stage:int in 6:
		s.flags.lys_echo=stage
		var flags:=s.flags.duplicate(true)
		basin.sync(s,true)
		expect(wing.visible==(stage>=2),"discovery stage "+str(stage))
		expect(young.visible==(stage==4) and lights.visible==(stage==5),"outcome "+str(stage))
		expect(s.flags==flags,"render leaves progress alone")
	var shell:=basin.get_node("Shell") as Node3D
	s.flags.lys_echo=1
	basin.sync(s,false)
	expect(shell.visible and not wing.visible,"closed shell")
	s.flags.lys_echo=2
	basin.sync(s,false)
	var height:=wing.position.y
	expect(not shell.visible and wing.visible,"shell opens on the matching pulse")
	var flash:=basin.get_node("Reply") as Node3D
	expect(flash.visible,"reply leaves the lens")
	s.elapsed+=.39
	basin.sync(s,false)
	var first:=flash.position
	s.elapsed+=.11
	basin.sync(s,false)
	expect(flash.visible and first.x<1 and flash.position.x>3,"lens sends two pulses")
	s.elapsed+=1.0
	basin.sync(s,false)
	expect(not flash.visible,"reply settles")
	expect(wing.position.y>height+1.0,"Veilwing rises out of the shell")
	s.flags.lys_echo=4
	var chick:=young.get_child(0) as Node3D
	var sibling:=young.get_child(1) as Node3D
	for reduced:bool in [false,true]:
		basin.sync(s,reduced)
		var before:=[wing.transform,left.transform,right.transform,chick.transform,sibling.transform]
		var start:=Time.get_ticks_usec()
		for i:int in 145:
			s.elapsed+=1.0/60.0
			basin.sync(s,reduced)
		print("Echo Basin sync mean ",(Time.get_ticks_usec()-start)/145.0," us, reduced ",reduced)
		var after:=[wing.transform,left.transform,right.transform,chick.transform,sibling.transform]
		for i:int in before.size():
			expect((before[i]==after[i])==reduced,"reduced motion "+str(i))
	expect(parts.size()==basin.find_children("*","MeshInstance3D",true,false).size(),"stable mesh count")
	basin.free()

func _lab() -> void:
	var stamp:="site:research_lab:%d:"%g.s.day
	var study:=g.session.modules.science as Science
	expect(Echo.objective(g.s)[0]=="research_lab","guide to Mira")
	expect(study.act(g.s,stamp+"reserve")=="","cannot file from the entrance")
	var lab:=_station("research_lab")
	expect(study.act(g.s,"site:research_lab:%d:reserve"%(g.s.day+1))=="","no stale reward")
	var gold:=g.s.gold
	var xp:int=g.s.mark.skills.get("exploration",0)
	# Branch from the same discovery in memory. Only the first path writes the QA record.
	var alternative:=Game.Session.new()
	var checkpoint:=g.archive.read_slot(1)
	expect(checkpoint!=null and checkpoint.place=="skyline" and Echo.pending(checkpoint),"pending lab visit saved")
	if checkpoint==null:return
	alternative.restore(checkpoint)
	alternative.s.pos=g.s.pos
	expect(click_choice(lab+"reserve") and not Echo.pending(g.s),"petition for a reserve")
	expect(study.act(g.s,lab+"beacon")=="" and study.act(g.s,lab+"reserve")=="","exclusive reserve")
	expect(g.s.mark.skills.get("exploration",0)==xp+45 and g.s.gold==gold,"reserve reward once")
	var saved:=g.archive.read_slot(1)
	expect(saved!=null and saved.flags.get("lys_echo")==4 and saved.mark.skills.get("exploration",0)==xp+45,"reserve persisted")
	var other:=alternative.s
	var desk:=alternative.modules.science as Science
	other.gold=2147483647
	expect(desk.act(other,lab+"beacon")=="" and Echo.pending(other) and other.gold==2147483647,"full purse keeps recording")
	other.gold=gold
	expect(desk.act(other,lab+"beacon")=="close" and other.flags.get("lys_echo")==5,"chart beacon")
	expect(desk.act(other,lab+"reserve")=="" and desk.act(other,lab+"beacon")=="","exclusive beacon")
	expect(other.gold==gold+30 and other.mark.skills.get("exploration",0)==xp,"beacon reward once")
	expect(not other.flags.has("field_studies") and not g.s.flags.has("field_studies"),"plate research remains separate")

func run() -> void:
	g.testing=true
	root.add_child(g)
	await settle()
	g.field.use_3d=true
	g.session.begin(1,1927,1)
	g._activate()
	g.set_process(false)
	g.set_physics_process(false)
	g.s.flags.hints=false
	var origin:=g.s.pos
	_landing_guards()
	expect(Echo.valid({}),"older records")
	for bad:Variant in [-1,6,2.0,"2",null,false,{},[]]:
		expect(not Echo.valid({"lys_echo":bad}),"invalid progress "+str(bad))
	expect(not g.session.cross("moon_walk"),"no direct crossing")
	await _travel("starport")
	var route:=Routes.new()
	var shuttle:=_station("shuttle")
	expect(route.act(g.s,shuttle+"land")=="","no landing from Haven orbit")
	expect(click_choice(shuttle+"fly1") and g.s.flags.get("sky_destination")==1,"fly to Lys")
	expect(route.act(g.s,"site:shuttle:%d:land"%(g.s.day+1))=="","no stale landing")
	interact("shuttle")
	expect(click_choice(shuttle+"land") and g.s.place=="moon_walk","land")
	if g.s.place!="moon_walk":quit(1);return
	g._render(.016)
	expect(g.field._scene._dressing is Basin,"live surface")
	var stage:=g.field._scene
	expect(stage._contacts.multimesh.visible_instance_count==0 and stage._portals.is_empty() and stage._flares.is_empty(),"no props or shadows carried from Haven")
	var sheet:=stage._dressing.get_node("Basin/Stone") as MeshInstance3D
	expect(sheet.material_override is ShaderMaterial,"etched surface")
	var camera:=g.field._scene.camera as Camera3D
	var bounds:=Rect2(Vector2.ZERO,camera.get_viewport().get_visible_rect().size)
	for target:Vector2i in Routes.TARGETS:
		var at:=Vector3(target.x,1.0,target.y)
		expect(not camera.is_position_behind(at) and bounds.has_point(camera.unproject_position(at)),"station in landing view "+str(target))
	var landed:=g.archive.read_slot(1)
	expect(landed!=null and landed.place=="moon_walk","landing checkpoint")
	if landed!=null:
		landed.flags.lys_echo=6
		expect(not g.archive.write(landed),"archive rejects invalid progress")
		landed.flags.erase("lys_echo")
		landed.flags.sky_destination=2
		expect(not g.archive.write(landed),"archive rejects a surface save in the wrong orbit")
		landed.flags.sky_destination=1
	expect(Echo.objective(g.s)[0]=="ice_fault","first objective")
	expect(route.act(g.s,"site:ice_fault:%d:listen"%g.s.day)=="","cannot hear from landing pad")
	var early:=_station("veil_nest")
	expect(route.act(g.s,early+"record")=="","no record before discovery")
	g._back()
	var fault:=_station("ice_fault")
	expect(click_choice(fault+"listen") and Echo.objective(g.s)[0]=="lens_pole","listen")
	expect(route.act(g.s,fault+"listen")=="","cannot repeat listen")
	var lens:=_station("lens_pole")
	for wrong:String in ["single","triple"]:
		expect(click_choice(lens+wrong) and g.s.flags.get("lys_echo")==1,"retry "+wrong)
	expect(click_choice(lens+"double") and Echo.objective(g.s)[0]=="veil_nest","match pulse")
	expect(route.act(g.s,lens+"double")=="","cannot repeat discovery")
	var roost:=_station("veil_nest")
	expect(click_choice(roost+"record") and Echo.pending(g.s),"take recording")
	expect(Echo.objective(g.s)[0]=="exit","guide back to shuttle")
	expect(route.act(g.s,roost+"record")=="","cannot repeat recording")
	g._title()
	g._action("continue")
	await settle()
	expect(g.s!=null and g.s.place=="moon_walk" and Echo.pending(g.s),"restore surface discovery")
	if g.s==null:quit(1);return
	_leave()
	expect(g.s.place=="starport" and g.s.near("shuttle"),"return to the Observatory shuttle")
	expect(Echo.objective(g.s)[0]=="exit","guide home for Skyline")
	_leave()
	expect(g.s.mode=="field" and g.s.pos.is_equal_approx(origin),"return to Haven")
	await _travel("skyline")
	_lab()
	expect(not g.archive.occupied(2),"isolated record")
	if landed!=null:_art(landed)
	await g.music.shutdown()
	g.queue_free()
	await process_frame
	print("Echo Basin ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)
