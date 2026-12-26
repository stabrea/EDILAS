extends SceneTree
## Real session -> water route -> articulated pilgrim. No render or player record.
const Session=preload("res://core/session.gd")
const Hydro=preload("res://journey/waterworks.gd")
const Stage=preload("res://pilgrimage3d/waterworks.gd")
const Hero=preload("res://pilgrimage3d/hero.gd")
var g:=Session.new()
var art:=Stage.new()
var actor:=Hero.new()
var checks:=0
var failures:=0
var rope_error:=0.0
var cup_error:=0.0
var mouth_error:=0.0

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	run.call_deferred()

func expect(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		if failures<8:printerr("FAIL well ",label)
		failures+=1

func tick(route:String,quiet:=false)->void:
	actor.position=Vector3(g.s.pos.x,0,g.s.pos.y)
	actor.pose(0,0,"idle",0)
	art.sync(g.s,g.world,route,1./60.,quiet)
	art.pose(actor,g.s)

func hand(i:int)->Vector3:
	return art.to_local(actor._hands[i].global_transform*Stage.HANDLE)

func sample(route:String,n:int)->void:
	var s:=g.s
	var prior:=var_to_bytes([s.pos,s.hp,s.stamina,s.flags,s.story,s.bag,s.weapon])
	var first:=false
	var second:=false
	for i in n:
		tick(route)
		expect(not actor._weapon.visible and art.at_well and art._return.visible,"weapon stowed")
		var dst:Vector3=art._bucket.position+Vector3.UP*.357
		expect((art._line.transform*Vector3.DOWN).distance_to(dst)<.001,"pail handle hangs from line")
		expect(absf(art._bucket.position.y+art._knot.position.y-1.507)<.001,"equal rope travel")
		if art._use>.32 and art._use<.54:
			first=true
			rope_error=maxf(rope_error,hand(0).distance_to(Vector3(0,art._knot.position.y-.038,art.HAUL_Z)))
		if art._use>.59 and art._use<.82:
			second=true
			rope_error=maxf(rope_error,hand(1).distance_to(Vector3(0,art._knot.position.y+.288,art.HAUL_Z)))
	expect(first and second and rope_error<.008,"hands grip separate pulls "+str(rope_error))
	expect(prior==var_to_bytes([s.pos,s.hp,s.stamina,s.flags,s.story,s.bag,s.weapon]),"animation does not change live data")

func run()->void:
	root.add_child(actor)
	root.add_child(art)
	for j in 3:
		g.begin(1,1927,1)
		var s:=g.s
		var look:Dictionary=Hero.Appearance.preset(j)
		actor.configure(look,j==2)
		var left:Mesh=actor._hands[1].mesh
		var right:Mesh=actor._hands[0].mesh
		s.pos=[Vector2(3,2),Vector2(3,-1),Vector2(4,1)][j]
		expect(g.interact(g.world.lookup("well"))=="go:story:water","first time")
		sample("story:water",200)
		expect(art._contents.visible and art._bucket.position.y>.72 and Hydro.stage(s)==Hydro.EMPTY,"ward water separate")
		tick("")
		expect(not art.visible and actor._weapon.visible and actor._hands[0].mesh==right and actor._hands[1].mesh==left,"restore original gear")
		tick("water:well")
		s.stamina=52
		g.water.act(s,"pail:sip:0")
		expect(s.stamina==52,"empty pail")
		g.water.act(s,"pail:draw:0")
		sample("water:well",110)
		g.water.act(s,"pail:sip:1")
		g.water.act(s,"pail:sip:2")
		expect(s.stamina==50 and Hydro.stage(s)==Hydro.CARRY,"one drink per bucket")
		for i in 140:
			tick("water:well")
			var local:=hand(0)
			cup_error=maxf(cup_error,local.distance_to(art._ladle.transform*Stage.LADLE_HANDLE))
			if art._use>.53 and art._use<.69:
				var mouth:=actor._head.global_transform*Vector3(0,-.09,.124)
				mouth_error=maxf(mouth_error,mouth.distance_to(art._ladle.global_transform*Stage.LADLE_LIP))
		expect(cup_error<.025 and mouth_error<.003,"sip contacts")
		tick("water:well",true)
		expect(not actor._weapon.visible and not art._ladle.visible and art._spray.get_surface_count()==0,"settled quiet")
		tick("")
		expect(not actor._weapon.visible and art._carry,"stow while carrying")
		g.move_to("room","home",0,1,Vector2(0,-3))
		g.water.act(s,"pail:pour:2")
		expect(Hydro.stage(s)==Hydro.BASIN,"water still usable")
	await play_route()
	print("Well ",checks," checks, ",failures," failures. Rope ",rope_error," m. Cup ",cup_error," m. Lip ",mouth_error," m")
	art.queue_free()
	actor.queue_free()
	await process_frame
	quit(int(failures>0))

func play_route()->void:
	var app:=preload("res://main.gd").new()
	app.testing=true
	app.touch_platform=true
	app.field.use_3d=true
	root.size=Vector2i(1280,720)
	root.add_child(app)
	app.set_process(false)
	app.set_physics_process(false)
	await process_frame
	app.session.begin(1,1927,1)
	app._activate()
	app.s.pos=Vector2(3,-1)
	app.s.story.ember=true
	app._render(.016)
	app._action("interact")
	await process_frame
	app._render(.016)
	var scene:=app.field._scene
	var well:=scene._waterworks
	expect(app.stack.back()=="story:water" and app.folio._source_data.get("beside_world",false),"story renders beside well")
	expect(well.visible and well.at_well and well._motion=="ward","first use begins the pull")
	var pilgrim:Hero=scene._cast.hero
	expect(not pilgrim._weapon.visible,"first-use sword stowed")
	for size:Vector2i in [Vector2i(1280,720),Vector2i(1280,1140),Vector2i(1680,720)]:
		root.size=size
		await process_frame
		await process_frame
		app._render(.016)
		var area:=root.get_visible_rect()
		for point:Vector3 in [pilgrim._head.global_position,pilgrim._hands[0].global_position,well._bucket.global_position,pilgrim.position]:
			var v:=scene.camera.unproject_position(point)
			expect(area.has_point(v) and not app.folio.book.get_global_rect().has_point(v),"framing "+str([size,v]))
	app._select("go:water:well")
	app._render(.016)
	expect(well.at_well and not well._contents.visible,"household bucket separate")
	app._select("pail:draw:0")
	for i in 24:app._render(.016)
	expect(well._bucket.position.y<.22 and not pilgrim._weapon.visible,"draw reaches shaft")
	for i in 100:app._render(.016)
	app._select("pail:sip:1")
	for i in 91:app._render(.016)
	expect(well._ladle.visible and not pilgrim._weapon.visible,"drink appears in actual route")
	app._select("close")
	app._render(.016)
	expect(not well.at_well and well._carry and app.s.pos==Vector2(3,-1),"returns to same place")
	await app.music.shutdown()
	app.queue_free()
	await process_frame
