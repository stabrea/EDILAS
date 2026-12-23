extends "res://tests/crossings_test.gd"
## Exercise the same route buttons, collision grid and checkpoint hooks as a player.
func station(i:int) -> String:
	var id:String=Routes.STOPS.rainmarket[i][0]
	var p:=Vector2(Routes.TARGETS[i])+Vector2.DOWN
	expect(walk(Vector2(g.s.pos.x,1)) and walk(Vector2(p.x,1)) and walk(p),"approach "+id)
	g._render(.016)
	interact(id)
	expect(not g.stack.is_empty() and g.stack.back()=="expedition:"+id,"choice "+id)
	return "site:%s:%d:"%[id,g.s.day]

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
	var gold:=g.s.gold
	g._open("root:pause")
	expect(click_choice("go:root:wayglass"),"pause")
	await settle()
	g.wayglass.rows[0].pressed.emit()
	expect(click_choice("do:cross:rainmarket"),"journey")
	expect(g.s.place=="rainmarket" and g.s.mode=="room","new place")
	if g.s.place!="rainmarket":quit(1);return
	expect(g.archive.read_slot(1)!=null,"checkpoint arrival")
	var route:=Routes.new()
	expect(route.act(g.s,"site:market_radio:1:crank")=="","remote input denied")
	var call:=station(1)
	g._back()
	expect(not g.s.flags.has("market_call") and g.s.gold==gold,"decline")
	interact("market_bus")
	expect(click_choice(call+"call") and Routes.RainRoute.objective(g.s)[0]=="market_radio","ask")
	var bakery:=station(0)
	g.s.trade({},{"apple":1})
	var apples:=g.s.count("apple")
	expect(click_choice(bakery+"coil") and g.s.count("apple")==apples-1,"trade")
	expect(route.act(g.s,bakery+"coil")=="" and g.s.count("apple")==apples-1,"do not double spend")
	var relay:=station(2)
	expect(route.act(g.s,relay+"crank")=="" and g.s.flags.has("market_spool"),"cannot discard paid coil")
	expect(click_choice(relay+"fit"),"fit coil")
	g._render(.016)
	var saved:=g.archive.read_slot(1)
	expect(saved!=null and saved.place=="rainmarket" and saved.flags.get("market_lights",false) and not saved.flags.has("market_spool"),"power checkpoint")
	expect(g.field._scene._passengers!=null and g.field._scene._dressing._sign.visible,"visible power")
	var shelter:=station(1)
	expect(click_choice(shelter+"fare") and g.s.gold==gold+14,"reward")
	expect(route.act(g.s,shelter+"fare")=="" and g.s.gold==gold+14,"once")
	var minute:=g.s.minute
	interact("market_bus")
	expect(click_choice(shelter+"shift") and g.s.gold==gold+26 and g.s.minute==minute+60,"one paid hour")
	expect(route.act(g.s,shelter+"shift")=="" and g.s.gold==gold+26,"no extra shift")
	var orders:=station(0)
	var skewers:=g.s.count("skewer")
	expect(click_choice(orders+"meal") and g.s.count("skewer")==skewers+1 and g.s.gold==gold+20,"takeaway")
	g._title()
	g._action("continue")
	await settle()
	expect(g.s!=null and g.s.place=="rainmarket" and g.s.flags.market_fare and g.s.gold==gold+20,"reload")
	expect(walk(Vector2(-4,2)) and walk(Vector2(0,3)),"leave")
	interact("exit")
	g._render(.016)
	expect(g.s.mode=="field" and g.s.pos.is_equal_approx(origin) and g.field._scene._passengers==null,"free cast on return")
	expect(not g.archive.occupied(2),"neighboring record")
	for task:String in ["crank","crystal"]:
		var sim:=Game.Session.new()
		sim.begin(1,1927,1)
		expect(sim.cross("rainmarket"),"alternative")
		sim.s.pos=Vector2(4,-1)
		sim.s.stamina=15
		var prefix:="site:market_radio:%d:"%sim.s.day
		expect(route.act(sim.s,prefix+"crank")=="" and sim.s.stamina==15,"tired")
		sim.s.stamina=35
		sim.s.trade({},{"crystal":1})
		var n:=sim.s.count("crystal")
		expect(route.act(sim.s,prefix+task)=="close" and route.act(sim.s,prefix+task)=="","alternative once")
		expect(sim.s.stamina==(15 if task=="crank" else 35) and sim.s.count("crystal")==n-int(task=="crystal"),"exact cost")
	expect(not Routes.RainRoute.valid({"market_lights":"yes"}) and not Routes.RainRoute.valid({"market_fare":true}) and Routes.RainRoute.valid({}),"archive validation")
	await g.music.shutdown()
	g.queue_free()
	await process_frame
	print("Rainmarket ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)
