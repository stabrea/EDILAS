extends SceneTree
const Space=preload("res://combat/space.gd")
const Session=preload("res://core/session.gd")
const Archive=preload("res://core/archive.gd")
const Order=preload("res://community/firewood.gd")
const Lane=preload("res://pilgrimage3d/firewood.gd")
const Cast=preload("res://pilgrimage3d/ensemble.gd")
const Tavern=preload("res://community/tavern.gd")
const Figure=preload("res://pilgrimage3d/figures.gd")
var count:=0
var failed:=0
func check(ok:bool,reason:String)->void:
	count+=1
	if not ok:
		if failed<6:printerr("FAIL firewood ",reason)
		failed+=1

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	run.call_deferred()

func run()->void:
	quit(1)
	for south in [false,true]:
		exercise(south)
	print("Firewood ",count," checks, ",failed," failures")
	quit(int(failed>0))

func exercise(south:bool)->void:
	var g:=Session.new()
	g.begin(1,1927,1,null,south)
	var s:=g.s
	var group:=Cast.new()
	root.add_child(group)
	var lane:=group._courier
	var fire:=g.craft.panel(s,"recipes:workbench")
	check(not fire.rows.any(func(r:Dictionary)->bool:return r.id.begins_with("kindling")),"away from the public bench")
	s.pos=Vector2(-4,3)
	check(Order.offered(s),"standing at the bench")
	s.bag.erase("wood")
	g.craft.act(s,"kindling:1")
	check(Order.ticket(s).is_empty(),"no payment on an empty pack")
	check(s.trade({},{"wood":6}),"supply")
	s.clock=.72
	check(g.craft.panel(s,"recipes:workbench").rows[0].id=="kindling:1","visible action")
	check(g.craft.act(s,"kindling:1")=="close" and s.count("wood")==4,"check out")
	g.craft.act(s,"kindling:1")
	check(s.count("wood")==4 and Order.waiting(s),"no duplicate orders")
	var book:=Archive.new("test_wood_"+str(OS.get_process_id()))
	g.advance(5)
	check(book.write(s),"save in transit")
	var restored:=book.read_slot(1)
	if not restored:printerr("FAIL restoration ",book.error);failed+=1;return
	g.restore(restored)
	s=g.s
	check(is_equal_approx(Order.age(s),5),"clock restored")
	var tag:float=s.flags.tankard_wood.start
	var arrival:=Order.arrival(s)
	check(arrival==(26. if south else 11.),"layout delivery time")
	g.advance(6)
	g.move_to("room","tavern",0,1,Vector2(0,-2))
	var offer:bool=Tavern.panel(s,"tavern").rows.any(func(r:Dictionary)->bool:return r.id.contains(":broth:"))
	check(offer!=south,"only legacy short walk served at minute eleven")
	if south:check(not Order.collect(s,"1") and not Order.warm(s),"load still on the road")
	g.move_to("field","",0,1,Vector2(-4,3))
	var prev:=Vector3.ZERO
	var prev_actor:=Vector3.ZERO
	var last:=Lane.HOME if south else 20.1
	var length:=0.
	var worst_step:=0.
	var greatest_error:=0.0
	for i in range(0,ceili(last*30.)):
		var t:=float(i)/30
		s.minute=int(floor(tag+t))-s.day*1440
		s.clock=fposmod(tag+t,1.0)
		lane.sync(s,false,group._shadow)
		if not lane.carrier:printerr("FAIL missing actor");failed+=1;return
		check(lane.carrier.visible and lane.load_mesh.visible,"carrier and logs")
		if i>0:
			var step:=lane.carrier.position.distance_to(prev_actor)
			worst_step=maxf(worst_step,step)
			if t<arrival:length+=step
			check(lane.load_mesh.position.distance_to(prev)<0.125,"bundle continuity at "+str(t))
		prev_actor=lane.carrier.position
		prev=lane.load_mesh.position
		if south:
			var point:=Vector2(prev_actor.x,prev_actor.z)
			check(Space.fits(s,point) and g.world.region_at(Vector2i(point.round()))==0,"safe south road "+str(point))
			check(Order.warm(s)==(t>=arrival),"heat follows delivery")
			if t>=arrival:check(prev==Lane.SOUTH_DROP,"bundle stays put")
		if t>1.25 and t<arrival-1.4:
			var actor:=lane.carrier
			for side:int in [-1,1]:
				var hand:MeshInstance3D=actor._joints.wrist_l if side<0 else actor._joints.wrist_r
				var dest:=lane.load_mesh.global_transform*Vector3(side*.222,-.064,.051)
				greatest_error=maxf(greatest_error,(hand.global_transform*Figure.GRIP).distance_to(dest))
	check(greatest_error<.028,"hand placement "+str(greatest_error))
	check(prev==(Lane.SOUTH_DROP if south else Lane.DROP) and Order.warm(s),"bundle reaches rack")
	check(worst_step<.060 and length>(27. if south else 7.),"walked rather than teleported")
	if south:
		s.pos=Vector2(g.world.lookup("tavern").p)+Vector2.DOWN*2.
		lane.sync(s,false,group._shadow)
		check(lane.visible and lane.rack.visible and lane.load_mesh.visible and Lane.RACK.distance_to(s.pos)<2.,"rack by new doorstep")
		check(Space.fits(s,Lane.RACK),"rack outside wall")
	print("Southbank ",south," distance ",length," m, largest step ",worst_step," m, max grip error ",greatest_error)
	g.advance(1)
	lane.sync(s,false,group._shadow)
	check(not lane.carrier.visible and lane.rack.visible,"carrier leaves a trace")
	check(not Order.collect(s,"1"),"no remote reward")
	g.move_to("room","tavern",0,1,Vector2.ZERO)
	lane.sync(s,false,group._shadow)
	check(lane.stew.visible and not lane.rack.visible and lane.vapor[0].visible,"stew is on the bar")
	lane.sync(s,true,group._shadow)
	check(not lane.vapor[0].visible and lane.stew.visible,"quiet serving")
	var warm:=Tavern._ambience(s)
	g.advance(1440)
	check(Tavern._ambience(s)==warm-3 and Order.waiting(s),"warmth fades, reward waits")
	var row:Dictionary=Tavern.panel(s,"tavern").rows[0]
	check(row.id.ends_with(":broth:1"),"claim at the counter")
	var n:=s.count("stew")
	var saved:Callable=s.trade_fn
	s.trade_fn=func(_state:Variant,_cost:Dictionary,_gain:Dictionary,_gold:int)->bool:return false
	g.social.act(s,row.id)
	check(Order.waiting(s) and s.count("stew")==n,"inventory refusal retains reward")
	s.trade_fn=saved
	check(g.social.act(s,row.id)=="close" and s.count("stew")==n+1,"earned meal")
	g.social.act(s,row.id)
	check(not Order.waiting(s) and s.count("stew")==n+1,"stale claim ignored")
	lane.sync(s,false,group._shadow)
	check(not lane.visible,"bowl disappears")
	g.move_to("field","",0,1,Vector2(-4,3))
	check(Order.offered(s) and g.craft.act(s,"kindling:1")=="","new day rejects stale ticket")
	check(g.craft.act(s,"kindling:2")=="close","repeat next day")
	group.free()
