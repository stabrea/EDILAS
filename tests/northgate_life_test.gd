extends SceneTree
const Field=preload("res://view/field.gd")
const Session=preload("res://core/session.gd")
const District=preload("res://community/northgate.gd")
const Stall=preload("res://pilgrimage3d/market_stall.gd")
const Ward=preload("res://combat/sanctuary.gd")
const Archive=preload("res://core/archive.gd")
var game:=Session.new()
var market:=District.new()
var failures:=0
var checks:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		if failures<10:printerr("FAIL Northgate life ",label)
		failures+=1

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	run.call_deferred()

func walkable()->Dictionary:
	var queue:Array[Vector2i]=[Vector2i.ZERO]
	var seen:Dictionary={Vector2i.ZERO:true}
	var cursor:=0
	while cursor<queue.size():
		var here:=queue[cursor]
		cursor+=1
		for diff:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var p:=here+diff
			if seen.has(p) or not Rect2i(-13,-26,26,32).has_point(p):continue
			if game.world.tile(p).solid:continue
			queue.append(p)
			seen[p]=true
	return seen

func routes()->void:
	var s:=game.s
	var seen:=walkable()
	var atlas:=game.world.atlas
	check(atlas.neighbors.size()==4 and atlas.vendors.size()==10,"population")
	check(game.world.tile(Vector2i(-7,-8)).object=="tree","orchard preserved")
	for y in range(-10,-2):
		check(seen.has(Vector2i(-8,y)),"clear entrance")
	for y:int in [-9,-10,-15,-16,-21]:
		for x in range(-12,13):
			var p:=Vector2i(x,y)
			check(seen.has(p) and game.world.tile(p).ground=="road","paved street "+str(p))
	var last:Dictionary={}
	var people:Array[Dictionary]=atlas.neighbors+atlas.vendors
	for minute in 1440:
		s.minute=minute
		game.world.schedule(s)
		var used:Dictionary={}
		for actor:Dictionary in people:
			var p:Vector2i=actor.p
			var previous:Vector2i=last.get(actor.id,p)
			if not seen.has(p) or used.has(p) or p.distance_squared_to(previous)>1 or not Ward.protected_at(s,Vector2(p)) or not game.world.tile(p).protected:
				check(false,"%s at %d, %s to %s"%[actor.id,minute,previous,p])
			used[p]=true
			last[actor.id]=p
	for i in 4:
		var porch:=District.cottage(i)+Vector2i.DOWN*2
		check(seen.has(porch) and District.resident_at(i,0)==porch and District.resident_at(i,480).y in [-16,-17,-18] and District.resident_at(i,800).y in [-10,-11,-12],"errand route")
	for i in 10:
		check(game.world.tile(District.home(i)+District.COUNTER).solid,"counter collision")
		check(seen.has(District.home(i)+Vector2i.DOWN*2),"clear threshold")

func goods()->void:
	var s:=game.s
	s.minute=480
	game.world.schedule(s)
	s.gold=1000
	for i in 10:
		var porch:=game.world.lookup("porch_"+str(i))
		var counter:=Stall.make(porch,s) as Stall
		check(counter.lots.size()==3 and counter.lots[0].mesh.get_surface_count()>0,"stocked "+str(i))
		s.pos=Vector2(District.home(i)+Vector2i.DOWN*2)
		check(game.interact(porch)=="go:street:"+porch.id,"porch counter")
		market.act(s,District.receipt(s,i,"buy"))
		counter.sync(s)
		check(counter.lots[1].visible and not counter.lots[2].visible,"sold one "+str(i))
		s.minute=1200
		counter.sync(s)
		check(counter.shutter.visible and not counter.lots[0].visible,"closed")
		# Advance through midnight so stall restocking and the purchased
		# food share a calendar before the strict archive round trip.
		game.advance(12*60)
		check(s.minute==480 and s.day==i+2,"next market morning")
		counter.sync(s)
		check(not counter.shutter.visible and counter.lots[2].visible,"restocked")
		counter.free()
	check(s.count("stew")==0 and s.count("fish")==0 and s.count("egg")==1,"older purchases spoiled, recent eggs kept")

func errands()->void:
	var s:=game.s
	# A wet day sends residents to their porches, making handoff there
	# legitimate. Exercise that schedule, then test distance in dry weather.
	s.weather="rain"
	game.world.schedule(s)
	for i in 4:
		var porch:=District.cottage(i)+Vector2i.DOWN*2
		check(game.world.lookup("neighbor_"+str(i)).p==porch,"rain brings neighbor to porch")
	s.weather="clear"
	game.world.schedule(s)
	for i in 4:
		var actor:=game.world.lookup("neighbor_"+str(i))
		var house:=game.world.lookup("cottage_"+str(i))
		var entry:=Stall.make(house,s)
		check(entry.has_node("WindowBox"),"cottage frontage")
		entry.free()
		s.pos=Vector2(actor.p)
		check(game.interact(actor)=="go:street:"+actor.id,"talk to neighbor")
		var order:=District._order(s,i)
		check(market.panel(s,actor.id).rows[0].id==order.id,"offer")
		s.trade({},{order.item:2})
		var before:=s.count(order.item)
		var gold:=s.gold
		s.pos=Vector2(District.cottage(i)+Vector2i.DOWN*2)
		check(not s.near(actor.id),"dry morning neighbor is away")
		market.act(s,order.id)
		check(s.gold==gold and market.panel(s,house.id).rows.size()==1,"no remote delivery")
		s.pos=Vector2(actor.p)
		market.act(s,order.id)
		market.act(s,order.id)
		check(s.gold==gold+order.pay and s.count(order.item)==before-1,"one delivery")
		check(market.panel(s,actor.id).rows.size()==1,"request fulfilled")
	var book:=Archive.new("test_northgate_life_"+str(OS.get_process_id()),true)
	check(book.write(s),"saved")
	var restored:=book.read_slot(1)
	if not restored:
		check(false,"restore")
		return
	game.restore(restored)
	check(game.world.atlas.neighbors.size()==4 and restored.flags.errand_3==restored.day,"household restored")
	restored.flags.erase("northgate_life")
	game.restore(restored)
	check(game.world.atlas.neighbors.is_empty() and game.world.atlas.vendors.size()==10,"legacy streets")
	check(not game.world.tile(District.home(0)+District.COUNTER).solid,"no counter imposed on legacy street")

func live_street()->void:
	var field:=Field.new()
	var s:=game.s
	s.minute=360
	game.world.schedule(s)
	s.pos=Vector2(game.world.lookup("vendor_0").p)
	field.use_3d=true
	root.add_child(field)
	field.bind(game.world,null,game.combat,game.craft,game.puzzle,game.cache_collected)
	field.refresh(s,{},"",Vector2i.ZERO,true,false)
	var scene:=field._scene
	var body:Dictionary=scene._cast._bodies.vendor_0
	check(not s.blocked(Vector2i(body.pos.round())) and body.pos.distance_to(s.pos)>.5,"sidestep avoids counter")
	var shop:=scene._objects.porch_0.node.get_node("MarketStall") as Stall
	check(shop.lots.size()==3 and shop.lots[2].visible,"shop display in live scene")
	market.act(s,District.receipt(s,0,"buy"))
	field.refresh(s,{},"",Vector2i.ZERO,true,false)
	check(not shop.lots[2].visible and shop.lots[1].visible,"refresh after sale on paused clock")
	s.minute=1200
	s.pos=Vector2(-8,-20)
	game.world.schedule(s)
	field.refresh(s,{},"",Vector2i.ZERO,true,false)
	check(scene._cast._bodies.has("neighbor_0") and scene._cast._bodies.neighbor_0.actor.work.duty=="lamp","evening at cottage")
	check(scene._objects.cottage_0.node.has_node("MarketStall/WindowBox"),"live cottage")
	field.free()

func run()->void:
	for seed_id:int in [-1,29,1927]:
		game.begin(1,seed_id,1)
		routes()
	if not failures:
		live_street()
		game.begin(1,1927,1)
		goods()
		errands()
	print("Northgate life ",checks," checks, ",failures," failures")
	quit(int(failures>0))
