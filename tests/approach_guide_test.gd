extends SceneTree
const Game=preload("res://main.gd")
const Path=preload("res://journey/approach_guide.gd")
const Body=preload("res://combat/space.gd")
var g:=Game.new()
var checks:=0
var errors:=0

func expect(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		errors+=1
		if errors<10:printerr("FAIL ",msg)

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	run.call_deferred()

func compass(expected:Vector2)->void:
	var pos:=g.s.pos
	var f:=g.field
	for i in range(12):
		f.orbit.drag(Vector2(1280./12.,0),Vector2(1280,720))
		f.orbit.advance(.1,true)
		g._render(.1)
		expect(g.s.pos==pos,"no movement with look")
		expect(f.direction(g.hud._goal).dot(pos.direction_to(expected))>.999,"bearing in chase view")
		expect(f._destination.get("p",Vector2.INF)==expected,"same world turn")
		if g.hud.relief.visible:
			expect(g.hud.relief._goal==expected,"same map turn")
	expect(g.hud.relief.visible,"map checked")

func run()->void:
	root.size=Vector2i(1280,720)
	g.testing=true
	g.touch_platform=true
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.field.use_3d=true
	await process_frame
	g.session.begin(1,1927,0,null,false)
	g._activate()
	var s:=g.s
	var world:=g.session.world
	var r:=Path.new()
	s.flags.pin="dungeon0"
	s.pos=Vector2(14,-2)
	var entrance:=world.lookup("dungeon0")
	var step:=Vector2(14,-5)
	var direction:=r.guide(s,world,entrance,.016)
	expect(direction.status=="route" and Vector2(direction.p)==step,"end of mine path")
	expect(g.field._scene.interaction(entrance)==step,"aim at walkable threshold")
	compass(step)
	for n in range(1,3):
		s.pos=Vector2(14.31,-2.-n)
		expect(r.guide(s,world,entrance,.02).remaining==3-n,"walking off center")
		expect(r._origin==Vector2i(14,-2),"reuse route")
	s.pos=step
	expect(r.guide(s,world,entrance,.02).status=="arrived","entrance reached")
	s.pos=Vector2(90,0)
	expect(r.guide(s,world,entrance,.02).status=="bearing","long trek without large grid")
	for id in ["dungeon0","dungeon1"]:
		for level in range(1,world.floor_count(0 if id=="dungeon0" else 1)+1):
			g.session.move_to("dungeon",id,0 if id=="dungeon0" else 1,level)
			var shrine:=world.lookup("shrine")
			var start:=Vector2i(s.pos.round())
			var path:=Path.search(s,world,start,shrine.p)
			expect(not path.is_empty(),"reachable "+id+str(level))
			if path.is_empty():continue
			expect(path.back().distance_to(shrine.p)<=1.,"finishes within reach")
			var last:=start
			for p:Vector2i in path:
				expect(Body.fits(s,Vector2(p)) and p.distance_to(last)<=1.,"walkable step")
				last=p
			var turn:=r.guide(s,world,shrine,.01)
			if turn.status=="route":
				compass(Vector2(turn.p))
				if turn.p!=path.back():
					s.pos=Vector2(turn.p)-s.pos.direction_to(Vector2(turn.p))*.33
					g._render(.1)
					expect(g.hud._goal.length()>80,"no dead zone at bend")
			var stairs:=world.lookup("stairs")
			if stairs:
				s.pos=stairs.p
				expect(r.guide(s,world,stairs,.1).status=="arrived","no backtrack from landing")
			s.pos=start
			for d:Vector2i in Path.CARDINAL:
				var cell:Vector2i=shrine.p+d
				if world.interior.cells.has(cell):world.interior.cells[cell].solid=true
			g._render(.51)
			expect(g.hud._goal.is_zero_approx() and g.hud._target.contains("Path blocked"),"sealed shrine")
			expect(g.field._destination.is_empty() and not g.hud.relief._goal.is_finite(),"no phantom marker")
	g._map()
	expect(g.atlas._target=="shrine" and g.atlas._objective=="Find the shrine","mapped objective")
	g.music.shutdown()
	await create_timer(.25).timeout
	g.queue_free()
	await process_frame
	print("APPROACH GUIDE ",checks," checks ",errors," failures")
	quit(1 if errors else 0)
