extends SceneTree
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const State = preload("res://core/state.gd")
const Water = preload("res://journey/waterworks.gd")
const Well = preload("res://pilgrimage3d/waterworks.gd")
const Hero = preload("res://pilgrimage3d/hero.gd")
var game:=Session.new()
var art:=Well.new()
var hero:=Hero.new()
var checks:=0
var failures:=0
var basin:=Vector3.INF
var surface:=PackedFloat32Array()
var biggest:=0.

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	run.call_deferred()

func expect(ok:bool, detail:String)->void:
	checks+=1
	if not ok:
		if failures<8:printerr("FAIL household ",detail)
		failures+=1

func tick(route:String,n:int=1,still:=false)->void:
	var s:=game.s
	for i in n:
		hero.position=Vector3(s.pos.x,0,s.pos.y)
		hero.rotation.y=atan2(s.facing.x,s.facing.y)
		hero.pose(s.elapsed,0.,"idle",0.)
		art.sync(s,game.world,route,1./60.,still)
		art.pose(hero,s)
		expect(art._bucket.global_transform.is_finite(),"finite pail")

func reload_game()->void:
	var vault:=Archive.new("test_pail",true)
	var values:Dictionary={}
	for key:String in vault._types:values[key]=game.s.get(key)
	var saved:=vault._hydrate(vault._encode(game.s.slot,1,var_to_bytes(values)),game.s.slot)
	expect(saved!=null and not saved.has_meta(Water.EVENT),"settled save without animation")
	if saved:game.restore(saved)

func trial(drink:bool)->void:
	game.begin(1,1927,0)
	var s:=game.s
	s.pos=Vector2(3,-1)
	s.facing=Vector2.DOWN
	game.interact(game.world.lookup("well"))
	tick("story:water")
	expect(hero.position.distance_to(Vector3(3,0,-1))<.02,"no entry snap")
	tick("story:water",205)
	expect(Water.amount(s)==0 and hero.position.distance_to(Vector3(3,0,.025))<.01,"ward flask separate")
	tick("water:well")
	game.water.act(s,"pail:draw:0")
	tick("water:well",109)
	expect(Water.amount(s)==8,"draw")
	var volume:=7 if drink else 8
	if drink:
		game.water.act(s,"pail:sip:1")
		game.water.act(s,"pail:sip:2")
		tick("water:well",145)
		expect(art._contents.position.y<.20,"water surface drops after drinking")
	expect(Water.amount(s)==volume,"one drink only")
	var last:=art._bucket.global_position
	for i in 50:
		tick("")
		var now:=art._bucket.global_position
		if i==0:expect(now.distance_to(last)<.035,"did not jump away from well rim")
		biggest=maxf(biggest,now.distance_to(last))
		last=now
		expect((hero._hands[1].global_transform*Well.HANDLE).distance_to(now+Vector3.UP*.357)<.002,"hand stays on bail")
	expect(hero.position.distance_to(Vector3(3,0,-1))<.01 and s.pos==Vector2(3,-1),"returns to movement")
	reload_game()
	s=game.s
	expect(Water.amount(s)==volume,"carried amount saved")
	game.move_to("room","home",0,1,Vector2(-.85,-2.65) if drink else Vector2(0,-3))
	tick("water:wash",68)
	if not basin.is_finite():basin=art._stand.global_position
	expect(art._stand.global_position==basin,"stand stays put")
	var pour:="pail:pour:%d"%(2 if drink else 1)
	game.water.act(s,pour)
	for i in 110:
		tick("water:wash")
		var pail:=maxf(0.,(art._contents.position.y-.022)/.189) if art._contents.visible and art._bucket.visible else 0.
		var bowl:=maxf(0.,(art._bowl.position.y-.602)/.115) if art._bowl.visible else 0.
		expect(absf((pail+bowl)*8.-volume)<.17,"visible transfer")
		if i==39:
			var old:=s
			reload_game()
			expect(Water.amount(game.s)==volume and Water.stage(game.s)==Water.BASIN,"interrupted pour committed once")
			game.restore(old)
	s=game.s
	surface.append(art._bowl.position.y)
	game.water.act(s,pour)
	expect(Water.amount(s)==volume and Water.stage(s)==Water.BASIN,"cannot pour twice")
	reload_game()
	s=game.s
	tick("water:wash",1,true)
	expect(is_equal_approx(art._bowl.position.y,surface[-1]),"settled amount restored")
	game.water.act(s,"pail:wash:%d"%(3 if drink else 2))
	tick("water:wash",110)
	expect(Water.amount(s)==0 and not art._bowl.visible,"water spent")

func run()->void:
	root.add_child(hero)
	root.add_child(art)
	hero.configure(Hero.Appearance.preset(0),false)
	trial(false)
	trial(true)
	expect(biggest<.15,"bounded movement at sixty frames per second")
	expect(surface[1]<surface[0],"drinking reduces basin volume")
	var s:=game.s
	s.flags[Water.LEDGER]={"step":Water.CARRY,"rev":2,"day":0,"sipped":true}
	expect(Water.amount(s)==7 and not s.flags[Water.LEDGER].has("ladles"),"legacy sip, no migration on read")
	s.flags[Water.LEDGER]={"step":Water.BASIN,"rev":3,"day":0}
	expect(Water.amount(s)==8,"legacy basin")
	print("Water conservation ",checks," checks, ",failures," failures. Largest pail step at handoff ",biggest)
	hero.queue_free()
	art.queue_free()
	await process_frame
	quit(1 if failures else 0)
