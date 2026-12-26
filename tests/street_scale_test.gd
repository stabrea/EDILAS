extends SceneTree
const Game=preload("res://main.gd")
const Road=preload("res://world/southbank.gd")
const Space=preload("res://combat/space.gd")
const Ward=preload("res://combat/sanctuary.gd")
var failures:=0
var checks:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<15:printerr("FAIL street ",label)

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func run()->void:
	var g:=Game.new()
	g.testing=true
	g.touch_platform=true
	root.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	g.field.use_3d=true
	await process_frame
	g.session.begin(1,1927,1)
	g._activate()
	g._resume()
	g.s.flags.hints=false
	g.touch.set_active(true)
	g.touch.layout_for(g.touch.safe_bounds(g.touch.size),g.touch.compact_window())
	g._render(.016)
	var finger:=InputEventScreenTouch.new()
	finger.index=7
	finger.position=g.touch._stick+g.touch._reach*Vector2.UP*.50
	finger.pressed=true
	g.touch._input(finger)
	var from:=g.s.pos
	for i in 24:g._physics_process(1./60.)
	var walked:=from.distance_to(g.s.pos)
	check(walked>.49 and walked<.57 and g.s.stamina==100.0,"partial stick = walk, no attack")
	var drag:=InputEventScreenDrag.new()
	drag.index=7
	drag.position=g.touch._stick+g.touch._reach*Vector2(.27,-.96)
	g.touch._input(drag)
	var v:=g.touch.travel_axis(Vector2.ZERO)
	check(v.x>.25 and v.x<.3 and v.length()>.98,"full tilt keeps unsnapped bearing")
	finger.pressed=false
	g.touch._input(finger)
	check(g.touch.travel_axis(Vector2.ZERO)==Vector2.ZERO,"release clears travel")
	var world:=g.session.world
	var road:=Road.new()
	for seed_id in [0,1927,-154,7744,3301,4050]:
		g.session.begin(1,seed_id,1)
		g._activate()
		var s:=g.s
		world=g.session.world
		var spots:={}
		for id:String in Road.PLOTS:
			var a:=world.lookup(id)
			var step_cell:=Vector2i(a.p)+Vector2i(0,2)
			var route:=road._route(s,Vector2i.ZERO,step_cell)
			check(not route.is_empty(),"route to "+id)
			for cell:Vector2i in route:
				check(Space.fits(s,Vector2(cell)),"route blocked")
				check(world.region_at(cell)==0,"journey starts outside ward")
			check(not road._route(s,step_cell,Vector2i(3,2)).is_empty(),"route to the well")
			check(Ward.protected_at(s,step_cell),"protected entrance")
			var area:=Road.footprint(a.p)
			for x in range(area.position.x,area.end.x):
				for y in range(area.position.y,area.end.y):
					var p:=Vector2i(x,y)
					check(not spots.has(p) and s.blocked(p),"footprint "+id)
					spots[p]=true
			if seed_id!=1927:continue
			s.facing=Vector2.UP
			s.pos=Vector2(a.p)+Vector2(0,1.79)
			g._render(.016)
			var shell:Node3D=g.field._scene._objects[id].node
			var center:=Vector2i(a.p)-Road.OFFSET
			check(shell.position==Vector3(center.x,0,center.y),"centred on parcel")
			check(shell.door.rotation.y>1.4 and shell.room.visible,"open")
			check(shell.room.scale==Vector3.ONE,"room unit scale")
			var seen:={}
			for child:Node3D in shell.room.get_children():
				if str(child.name).begins_with("Haven_"):
					seen[Vector2i(child.position.x,child.position.z)]=child
					check(child.scale==Vector3.ONE,"furniture scale")
			var outside:=s.pos
			s.pos.x+=.97
			for i in 20:g._threshold(.02,Vector2.UP)
			check(s.mode=="field","solid jamb")
			s.pos=outside
			for i in 13:g._threshold(.02,Vector2.UP)
			check(s.mode=="room" and s.place==id,"walk in "+id)
			g._render(.016)
			check(s.pos.distance_to(Vector2(0,5.1))<.01 and (Vector2(center)+s.pos).distance_to(outside)<.8,"step across threshold")
			check(g.field._scene._dressing.has_node("StreetView"),"view onto approach")
			for p:Vector2i in world.interior.cells:
				check(area.has_point(center+p),"floor fits parcel")
				if world.tile(p).object!="":check(seen.has(p),"street view furnishing")
			for furniture in world.anchors:
				if furniture.kind not in ["npc","exit","washdoor"]:check(seen.has(furniture.p),"matched "+furniture.id)
			for i in 13:g._threshold(.02,Vector2.DOWN)
			check(s.mode=="field" and s.pos.distance_to(outside)<.01,"walk out "+id)
			check(Game.Session.Crossings.can_depart(s),"travel from the street")
			s.battle.aggro=true
			check(not Game.Session.Crossings.can_depart(s),"no travel during combat")
			s.battle.aggro=false
			s.pos=Vector2.ZERO
		for a:Dictionary in world.anchors:
			if a.kind!="room":check(not spots.has(a.p),"overlap "+a.id)
	g.session.begin(1,1927,1,null,false)
	check(g.session.world.lookup("home").p==Vector2i(-5,0),"legacy preserved")
	await g.music.shutdown()
	g.queue_free()
	await process_frame
	print("Southbank ",checks," checks ",failures," failures")
	quit(int(failures>0))
