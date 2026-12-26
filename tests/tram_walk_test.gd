extends SceneTree
## Walk to and through the visible tram, ride in the same coordinates, then
## get off at the next door. Never position the player by test assignment.
const Session=preload("res://core/session.gd")
const Transit=preload("res://world/transit.gd")
const Skyline=preload("res://pilgrimage3d/skyline.gd")
const Archive=preload("res://core/archive.gd")
const Body=preload("res://combat/space.gd")
var g:=Session.new()
var city:=Skyline.new()
var actor:=Node3D.new()
var errors:=0
var total:=0
var dt:=1./60.
var count:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,msg:String)->void:
	total+=1
	if ok:return
	errors+=1
	if errors<10:printerr("FAIL railway ",msg," ",g.s.pos," ",g.s.flags.get(Transit.CAB))

func tick(dir:Vector2=Vector2.ZERO)->void:
	var s:=g.s
	var previous:=s.pos
	var before:=Transit.height(s)
	g.step(dt,{"move":dir})
	var rise:=Transit.height(s)
	check(absf(rise-before)<.12,"vertical continuity")
	check(s.pos.distance_to(previous)<.14,"horizontal continuity")
	check(Body.fits(s,s.pos),"ground under both feet")
	if count%6==0:
		city.sync(s,false)
		actor.position=Vector3(s.pos.x,0,s.pos.y)
		city.pose_rider(actor,s,false)
		check(absf(actor.position.y-rise)<.001,"matching height")
		if s.pos.y< -5.57:
			var local:=city._train.to_local(actor.position)
			check(absf(local.x+1.81)<1.32 and local.z>=-.49 and local.z<=.3,"inside carriage")
			check(absf(local.y-.11)<.002,"standing on floor")
	count+=1

func walk(to:Vector2)->bool:
	for i in 500:
		var v:=to-g.s.pos
		if v.length()<.045:return true
		tick(v.normalized())
	check(false,"cannot reach "+str(to))
	return false

func ride(from:String,dest:String)->void:
	var s:=g.s
	var before:=s.pos
	var cash:=s.gold
	var price:=Transit.fare(s)
	var text:="site:%s:%d:%s"%[from,s.day,dest]
	check(g.interact(g.world.lookup(from))=="go:expedition:"+from,"usable train")
	check(g.modules.expedition.act(s,text)=="close","destination selected")
	check(s.pos==before and s.gold==cash-price,"paid once without warp")
	check(g.modules.expedition.act(s,text)=="" and s.gold==cash-price,"duplicate prevented")
	for i in 80:tick(Vector2.DOWN)
	check(Transit.moving(s) and Transit.gap(s)<.01 and not s.pos.is_equal_approx(before),"door sealed before departure")
	var archive:=Archive.new("test_train",true)
	var data:Dictionary={}
	for key:String in archive._types:data[key]=s.get(key)
	var copy:=archive._hydrate(archive._encode(1,1,var_to_bytes(data)),1)
	check(copy!=null,"save mid-rail")
	if copy:
		check(copy.pos==s.pos and copy.gold==s.gold and Transit.moving(copy),"resume at same place")
		g.restore(copy)
		s=g.s
	for i in 370:
		if not Transit.moving(s):break
		tick()
	check(Transit.gap(s)>.99 and absf(s.pos.x-Transit.STOPS[dest])<.08,"open at requested stop")
	check(g.modules.expedition.act(s,text)=="" and s.gold==cash-price,"old offer invalid after arrival")

func run()->void:
	root.add_child(city)
	root.add_child(actor)
	g.begin(1,1927,1)
	check(g.cross("skyline"),"entered district")
	walk(Vector2(-1,1))
	walk(Vector2(-1,-3.1))
	check(g.modules.expedition.act(g.s,"site:rail_central:1:rail_east")=="","no remote purchase")
	walk(Vector2(-1,-4))
	for i in 21:tick(Vector2.LEFT)
	check(absf(g.s.pos.x+1.)<.30 and Transit.height(g.s)>.45,"rail guards the raised walk")
	walk(Vector2(-1,-4))
	walk(Vector2(-1,-5.12))
	check(g.s.blocked(Vector2i(-1,-6)),"track inaccessible before stop")
	walk(Vector2(-1,-6))
	walk(Vector2(0,-6))
	for i in 20:tick(Vector2.DOWN)
	check(g.s.pos.y< -5.7,"front wall blocks aisle")
	walk(Vector2(-1,-6))
	ride("rail_central","rail_east")
	walk(Vector2(3,-3))
	walk(Vector2(3,-6))
	g.s.flags.skyline_power="rail"
	ride("rail_east","rail_west")
	walk(Vector2(-5,-3))
	g.s.flags.skyline_supper=2
	walk(Vector2(-5,-6))
	ride("rail_west","rail_central")
	walk(Vector2(-1,-3))
	check(Transit.height(g.s)==0.,"ground at street")
	city.free()
	actor.free()
	print("Physical tram ",count," ticks, ",total," checks, ",errors," failures.")
	quit(1 if errors else 0)
