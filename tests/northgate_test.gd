extends SceneTree
const Game=preload("res://main.gd")
const District=preload("res://community/northgate.gd")
const Ward=preload("res://combat/sanctuary.gd")
var failed:=0
var checks:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		if failed<10:printerr("FAIL Northgate ",label)
		failed+=1

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	run.call_deferred()

func run()->void:
	var g:=Game.new()
	g.testing=true
	g.touch_platform=true
	root.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	var game:=g.session
	var market:=District.new()
	for seed_id:int in [1927,0,29,-1,421]:
		game.begin(1,seed_id,1)
		var s:=game.s
		check(game.world.atlas.vendors.size()==10,"residents")
		# Reach every front door on the same walkable map, from spawn.
		var queue:Array[Vector2i]=[Vector2i.ZERO]
		var seen:Dictionary={Vector2i.ZERO:true}
		while queue.size()>0:
			var here:=queue.pop_front() as Vector2i
			for diff:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var next:=here+diff
				if seen.has(next) or not Rect2i(-13,-21,26,27).has_point(next):continue
				if game.world.tile(next).solid:continue
				seen[next]=true
				queue.append(next)
		for minute:int in [0,359,360,367,378,482,729,967,1199,1200,1410]:
			s.minute=minute
			game.world.schedule(s)
			var occupants:Dictionary={}
			for i in 10:
				var id:="vendor_"+str(i)
				var trader:=game.world.lookup(id)
				check(seen.has(trader.p) and not occupants.has(trader.p),"path for "+id)
				check(Ward.protected_at(s,Vector2(trader.p)),"ward")
				occupants[trader.p]=true
				check(seen.has(District.home(i)+Vector2i.DOWN*2),"approach")
				s.pos=Vector2(trader.p)
				check(game.interact(trader)=="go:street:"+id,"talk")
				var rows:Array=market.panel(s,id).rows
				var sale:=rows.any(func(row:Dictionary)->bool:return row.id.contains(":buy:"))
				check(sale==District.on_shift(s),"hours")
	game.begin(1,1927,1)
	g._activate()
	var s:=g.s
	s.pos=Vector2(game.world.lookup("vendor_2").p)
	g._dispatch(game.interact(game.world.lookup("vendor_2")))
	check(g.stack==["street:vendor_2"],"opens via Use")
	var old:=District.price(s,3)
	var stamp:=District.receipt(s,2,"kitchen")
	g._select(stamp)
	check(g.stack.is_empty() and District.price(s,3)==old-3,"vote changes price")
	market.act(s,District.receipt(s,2,"watch"))
	check(District.rule(s)==2,"week lock")
	s.pos=Vector2(game.world.lookup("vendor_3").p)
	s.trade({},{"carrot":2})
	var gold:=s.gold
	var work:=District.receipt(s,3,"work")
	market.act(s,work)
	market.act(s,work)
	check(s.gold==gold+25 and District.price(s,3)==old-5,"one delivery and discount")
	var sale:=District.receipt(s,3,"buy")
	s.pos=Vector2.ZERO
	market.act(s,sale)
	check(s.gold==gold+25,"no distant sale")
	s.pos=Vector2(game.world.lookup("vendor_3").p)
	for i in 4:
		market.act(s,District.receipt(s,3,"buy"))
	check(s.count("stew")==3 and s.gold==gold+25-3*(old-5),"stock and money")
	check(g.save(false),"save")
	var restored:=g.archive.read_slot(1)
	if restored:
		game.restore(restored)
		check(restored.count("stew")==3 and District.rule(restored)==2 and game.world.atlas.northgate,"save restored")
		restored.flags.erase("northgate")
		game.restore(restored)
		check(not game.world.atlas.northgate and not game.world.lookup("vendor_2"),"old town unchanged")
	else:check(false,"restore")
	await g.music.shutdown()
	g.queue_free()
	await process_frame
	print("Northgate ",checks," checks, ",failed," failures")
	quit(int(failed>0))
