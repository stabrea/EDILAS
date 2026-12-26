extends SceneTree
const Game=preload("res://core/session.gd")
const Archive=preload("res://core/archive.gd")
const Transit=preload("res://world/transit.gd")
const Skyline=preload("res://pilgrimage3d/skyline.gd")
var n:=0
var failed:=0
var game:=Game.new()
var city:=Skyline.new()
var actor:=Node3D.new()

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,label:String)->void:
	n+=1
	if not ok:
		failed+=1
		printerr("FAIL commute ",label)

func press(station:String,op:String)->String:
	return game.modules.expedition.act(game.s,"site:%s:%d:%s"%[station,game.s.day,op])

func run()->void:
	quit(1)
	root.add_child(city)
	root.add_child(actor)
	game.begin(1,1927,1)
	check(game.cross("skyline"),"arrive")
	var s:=game.s
	var start:=s.pos
	check(press("tram","east")=="" and s.pos==start,"must reach station")
	s.pos=Vector2(0,-2)
	s.gold=0
	check(press("tram","east")=="" and s.pos==Vector2(0,-2) and not s.flags.has(Transit.RIDE),"no money")
	s.gold=90
	check(press("tram","east")=="close" and s.gold==88 and s.pos==Vector2(0,-2) and not s.near("diner"),"paid, still at departure")
	check(press("tram","east")=="" and s.gold==88,"no double fare")
	city.sync(s,false)
	city.pose_rider(actor,s,false)
	var a:=actor.position
	var deck:MeshInstance3D=city._commute._deck
	check(a==Vector3(0,0,-2) and deck.visible,"pilgrim boards")
	for i in 75:game.step(1./60.,{"move":Vector2.RIGHT})
	city.pose_rider(actor,s,false)
	var b:=actor.position
	check(b.y>.7 and absf(b.x-2)<.01 and b==deck.position,"airborne")
	var db:=Archive.new("commute",true)
	var data:Dictionary={}
	for key:String in db._types:data[key]=s.get(key)
	var arrival:=db._hydrate(db._encode(1,1,var_to_bytes(data)),1)
	check(arrival!=null and arrival.pos==s.pos and arrival.gold==s.gold and arrival.flags.has(Transit.RIDE),"reload safely in flight")
	if arrival:
		game.restore(arrival)
		s=arrival
	for i in 76:game.step(1./60.,{})
	city.pose_rider(actor,s,false)
	check(not deck.visible and s.near("diner") and s.gold==88,"landed after completing paid journey")
	check(press("diner","central")=="close" and s.gold==86 and s.near("diner"),"return trip starts on location")
	city.pose_rider(actor,s,true)
	check(deck.visible and s.flags.has(Transit.RIDE),"quiet ride preserves actual positions")
	for i in 151:game.step(1./60.,{})
	city.pose_rider(actor,s,true)
	check(not deck.visible and s.near("tram") and not s.flags.has(Transit.RIDE),"quiet arrival")
	check(press("tram","rail")=="close" and press("tram","west")=="close" and s.gold==85 and not s.near("research_lab"),"rail discount")
	city.sync(s,false)
	city.pose_rider(actor,s,false)
	var surfaces:=0
	var triangles:=0
	for mesh:MeshInstance3D in city.find_children("*","MeshInstance3D",true,false):
		if not mesh.is_visible_in_tree():continue
		for layer in mesh.mesh.get_surface_count():
			surfaces+=1
			triangles+=mesh.mesh.surface_get_array_index_len(layer)/3
	print("Ride ",surfaces," draws, ",triangles," triangles")
	check(surfaces<=48 and triangles<=33000,"active ride budget")
	for i in 151:game.step(1./60.,{"move":Vector2.ZERO})
	city.pose_rider(actor,s,false)
	check(not deck.visible and s.near("research_lab"),"completed discounted ride")
	s.pos=Vector2(4,-1)
	s.bag.erase("apple")
	check(press("diner","pack")=="" and Transit.supper(s)==0,"no apple")
	check(s.trade({},{"apple":1}),"supply")
	check(press("diner","pack")=="close" and s.count("apple")==0 and Transit.supper(s)==1,"supper tin")
	check(press("diner","pack")=="" and press("tram","deliver")=="","no stale buttons")
	check(press("diner","central")=="close" and press("tram","deliver")=="","no service from moving vehicle")
	for i in 151:game.step(1./60.,{})
	check(press("tram","deliver")=="close","delivered")
	var cash:=s.gold
	check(press("tram","deliver")=="" and press("tram","east")=="close" and s.gold==cash,"free pass")
	for i in 151:game.step(1./60.,{})
	game.advance(1440)
	check(Transit.fare(s)==0 and Transit.supper(s)==2,"keeps pass")
	var crew:=city._commute.riders
	for i in 321:
		s.elapsed=float(i)*.05
		city.sync(s,false)
		for worker:MeshInstance3D in crew:
			check(worker.position.is_finite() and worker.position.y>=0 and worker.position.y<1.8,"finite gait")
		if i==1:check(crew[0].visible and crew[0].position.y>1.5,"steps out")
		if i==120:check(crew[0].position.distance_to(crew[1].position)<.65 and crew[1].position.x>2,"sharing supper")
		if i==314:check(not crew[0].visible and not crew[1].visible,"boarded before the next shift")
	city.sync(s,true)
	var resting:=crew[0].transform
	s.elapsed+=2.0
	city.sync(s,true)
	check(crew[0].transform==resting,"quiet commute")
	city.free()
	actor.free()
	print("Commute ",n," checks ",failed," failures")
	quit(1 if failed else 0)
