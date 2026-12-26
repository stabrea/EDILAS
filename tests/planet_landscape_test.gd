extends SceneTree
## Traverse the rim by normal input. Exercise archive encoding in memory only.
const Session=preload("res://core/session.gd")
const Archive=preload("res://core/archive.gd")
const Port=preload("res://pilgrimage3d/starport.gd")
const Moon=preload("res://pilgrimage3d/moon_walk.gd")
const Trail=preload("res://world/moon_walk.gd")
const Grid=preload("res://pilgrimage3d/lys_surface.gd")
var checks:=0
var errors:=0
var game:=Session.new()

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		errors+=1
		if errors<8:printerr("FAIL landscape ",label)

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func walk(target:Vector2)->void:
	var count:=0
	while game.s.pos.distance_to(target)>.09 and count<2800:
		game.step(1./60.,{"move":game.s.pos.direction_to(target)})
		count+=1
	check(count<2800,"walk to "+str(target)+" reached "+str(game.s.pos))

func restore()->void:
	var db:=Archive.new("planet_fixture",true)
	var data:Dictionary={}
	for entry:String in db._types:data[entry]=game.s.get(entry)
	var encoded:=db._encode(game.s.slot,1,var_to_bytes(data))
	var decoded:=db._hydrate(encoded,game.s.slot)
	check(decoded!=null and decoded.place==game.s.place and decoded.pos==game.s.pos,"in-memory archive")
	if decoded:game.restore(decoded)

func route()->void:
	game.begin(1,1927,1)
	var home:=game.s.pos
	check(game.cross("starport"),"reach Observatory")
	walk(Vector2(0,18))
	walk(Vector2(0,1))
	walk(Vector2(18,1))
	walk(Vector2(20,0))
	check(game.interact(game.world.lookup("outer_shuttle"))=="go:expedition:outer_shuttle","board at ship")
	var route:Session.Crossings=game.modules.expedition
	check(route.act(game.s,"site:shuttle:%d:fly1"%game.s.day)=="","remote booking rejected")
	check(route.act(game.s,"site:outer_shuttle:%d:fly1"%game.s.day)=="close","fly to Lys")
	check(route.act(game.s,"site:outer_shuttle:%d:land"%game.s.day)=="do:land","surface departure")
	check(game.land_on_lys(),"land from shuttle")
	var footprint:=game.world.interior.cells.size()
	check(Trail.valid({}) and not Trail.valid({Trail.TRAIL:3}) and not Trail.valid({Trail.TRAIL:true}),"archive bounds")
	check(route.act(game.s,"site:sunken_relay:%d:align"%game.s.day)=="","remote rejected")
	walk(Vector2(-9,3))
	walk(Vector2(Trail.SITES[0]))
	check(game.interact(game.world.lookup("sunken_relay"))=="go:expedition:sunken_relay","relay in range")
	check(route.act(game.s,"site:sunken_relay:%d:align"%game.s.day)=="close","route unlocked")
	restore()
	check(Trail.objective(game.s)[0]=="crown_arch","second marker after reload")
	walk(Vector2(Trail.SITES[1]))
	var cmd:="site:crown_arch:%d:recover"%game.s.day
	var xp:int=game.s.mark.skills.get("exploration",0)
	check(route.act(game.s,cmd)=="close","recover survey log")
	check(route.act(game.s,cmd)=="" and game.s.mark.skills.get("exploration",0)==xp+30,"reward once")
	walk(Vector2(17,-140))
	restore()
	check(game.world.interior.cells.size()==footprint,"sparse footprint")
	check(Trail.objective(game.s)[0]=="exit" and Trail.stage(game.s)==0,"return guide independent of Echo")
	check(not game.s.blocked(Vector2i(1800,-742)),"distant floor")
	game.leave()
	check(game.s.place=="starport" and game.s.near("shuttle"),"rescue by shuttle")
	game.leave()
	check(game.s.pos==home and game.s.mode=="field","home on original road")
	print("Player traverse to (17,-140), allocated lunar cells ",footprint)

func projection()->void:
	var viewport:=SubViewport.new()
	viewport.own_world_3d=true
	viewport.size=Vector2i(1280,720)
	root.add_child(viewport)
	var camera:=Camera3D.new()
	camera.position=Vector3(0,2.3,6.)
	camera.rotation.x=-.27
	camera.far=86
	viewport.add_child(camera)
	camera.make_current()
	var port:=Port.new()
	viewport.add_child(port)
	port.sync(game.s,true)
	var bearing:=port._bodies[0].global_position-camera.global_position
	camera.rotation.y+=1.65
	port.sync(game.s,true)
	check(bearing.is_equal_approx(port._bodies[0].global_position-camera.global_position),"planet stays in orbit as camera turns")
	port.free()
	var moon:=Moon.new()
	viewport.add_child(moon)
	var sheet:=moon.sheet
	var n:=0
	var worst:=0
	var total:=0
	var last_y:=0.
	for i:int in 1300:
		game.s.pos=Vector2(.17*i,-.19*i)
		var then:=Time.get_ticks_usec()
		var builds:=sheet.builds
		moon.sync(game.s,false)
		var elapsed:=Time.get_ticks_usec()-then
		if sheet.builds!=builds:
			total+=elapsed
			n+=1
			worst=maxi(worst,elapsed)
		check(absf(moon.position.y+sheet.ground(game.s.pos))<.0001,"boots on ice")
		check(absf(last_y-moon.position.y)<.45,"no cliff or seam")
		check(sheet.points.size()==Grid.SIDE*Grid.SIDE,"fixed vertex count")
		last_y=moon.position.y
	print("Terrain rebuilds ",n," / 1300, mean ",total/maxf(n,1)," us, max ",worst," us")
	check(n<60 and n>25,"rebuild at grid crossings only")
	var points:=sheet.points.duplicate()
	var sample:=game.s.pos
	sheet.rebuild(1927,Vector2(-1024,947))
	sheet.rebuild(1927,sample)
	check(points==sheet.points,"sliding and cold generation agree")
	sheet.rebuild(137,sample)
	check(points!=sheet.points,"world seed changes terrain")
	viewport.free()

func run()->void:
	route()
	projection()
	print("Planet landscape ",checks," checks, ",errors," failures")
	quit(int(errors>0))
