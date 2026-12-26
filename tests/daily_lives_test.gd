extends SceneTree
## Time, household visits and return trips use the live campaign clock.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Lane = preload("res://community/northgate.gd")
const Lives = Lane.Lives
const Stall = preload("res://pilgrimage3d/market_stall.gd")
var game := Session.new()
var market := Lane.new()
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		if failures<12:printerr("FAIL daily lives ",label)
		failures += 1

func time_at(minute: int) -> void:
	game.s.minute=minute
	game.world.schedule(game.s)

func meet(id: String) -> Dictionary:
	var actor := game.world.lookup(id)
	game.s.pos = Vector2(actor.p)+Vector2.DOWN*.72
	check(game.interact(actor)=="go:street:"+id,"reach "+id)
	return market.panel(game.s,id)

func routes(weather: String) -> void:
	var s:=game.s
	s.weather=weather
	var cast:=game.world.atlas.residents+game.world.atlas.vendors+game.world.atlas.neighbors
	var last: Dictionary={}
	var station: Dictionary={}
	var state:=var_to_bytes([s.social,s.flags,s.pos,s.gold])
	for minute in 1440:
		time_at(minute)
		var used: Dictionary={}
		for actor: Dictionary in cast:
			var p: Vector2i=actor.p
			var previous: Vector2i=last.get(actor.id,p)
			var tile:=game.world.tile(p)
			if p.distance_squared_to(previous)>1 or used.has(p) or tile.solid or not tile.protected:
				check(false,"%s %d %s from %s to %s shared with %s, %s"%[weather,minute,actor.id,previous,p,used.get(p,""),tile])
			used[p]=actor.id
			last[actor.id]=p
		station[game.world.lookup("vendor_5").p]=true
		check(used.size()==23,"one home or workplace per person")
	check(state==var_to_bytes([s.social,s.flags,s.pos,s.gold]),"no changes from scheduling")
	if weather=="clear":
		check(station.size()>=36 and station.has(Vector2i(6,0)),"full forge trip")
	else:
		check(station.size()==1 and station.has(Vector2i(-10,-17)),"under cover")
		for i in 4:
			check(game.world.atlas.neighbors[i].p==Lane.cottage(i)+Vector2i.DOWN*2,"home at dusk")

func under_cover(mesh: ArrayMesh, x: float, z: float) -> bool:
	var triangles:=mesh.get_faces()
	for i in range(0,triangles.size(),3):
		if Geometry3D.segment_intersects_triangle(Vector3(x,1.92,z),Vector3(x,3,z),triangles[i],triangles[i+1],triangles[i+2])!=null:return true
	return false

func shelters() -> void:
	game.begin(1,1927,1)
	var s:=game.s
	s.weather="rain"
	time_at(520)
	for i in 10:
		var at:Vector2i=game.world.atlas.vendors[i].p-Lane.home(i)-Lane.COUNTER
		check(under_cover(Stall._frame(i),at.x+.04,at.y+.06),"vendor awning "+str(i))
	for i in 4:
		var at:Vector2i=game.world.atlas.neighbors[i].p-Lane.cottage(i)
		check(under_cover(Stall._planter(i),at.x+.04,at.y+.06),"cottage roof "+str(i))
	var counter:=Stall.make(game.world.lookup("porch_5"),s) as Stall
	check(not counter.shutter.visible,"counter trades under canvas")
	s.weather="clear"
	time_at(535)
	counter.sync(s)
	check(counter.shutter.visible and not counter.lots[0].visible,"counter shut while away")
	time_at(575)
	counter.sync(s)
	check(not counter.shutter.visible and counter.lots[0].visible,"return to counter")
	counter.free()

func lamp() -> void:
	game.begin(1,1927,1)
	var s:=game.s
	time_at(489)
	var greeting:=Lane.receipt(s,5,"greet")
	check(meet("vendor_5").body.contains("Garrett"),"invitation on the road")
	check(market.act(s,greeting)=="page:vendor_5" and market.act(s,greeting)=="","one greeting")
	check(s.social.bonds.vendor_5==20 and market.panel(s,"vendor_5").body.contains("Mina"),"memory opens")
	s.pos=Vector2(-10,-17)
	check(market.panel(s,"porch_5").rows.size()==1,"empty shop")
	var gold:=s.gold
	market.act(s,Lane.receipt(s,5,"buy"))
	check(s.gold==gold,"no absentee sale")
	time_at(520)
	check(meet("vendor_5").body.contains("hinge"),"meet the smith")
	check(Lives.smith_line(s,"")!="","smith sees arrival")
	var visit:=market.panel(s,"vendor_5")
	for cmd in ["buy","work"]:
		var absent:=Lane.receipt(s,5,cmd)
		check(not visit.rows.any(func(r):return r.id==absent),"no counter action at forge")
		check(market.act(s,absent)=="" and s.gold==gold,"stale stall action refused at forge")
	check(Lane.role(5,s.minute,s)=="lamp","merchant holds lantern")
	var offer:=Lane.receipt(s,5,"steady")
	s.pos=Vector2.ZERO
	check(market.act(s,offer)=="","out of reach")
	meet("vendor_5")
	s.companion="garrett"
	check(market.act(s,offer)=="","smith on expedition")
	s.companion=""
	check(market.act(s,offer)=="page:vendor_5" and market.act(s,offer)=="","one repair")
	check(s.social.bonds.garrett==10 and s.social.bonds.vendor_5==50 and s.social.bonds.neighbor_0==20,"shared credit")
	check(Lives.smith_line(s,"").contains("seam"),"witness remembers")
	time_at(553)
	var here:Vector2i=game.world.lookup("vendor_5").p
	var book:=Archive.new("test_daily_lives_"+str(OS.get_process_id()),true)
	check(book.write(s),"save walk "+book.error)
	var restored:=book.read_slot(1)
	if not restored:
		check(false,"restore walk")
		return
	game.restore(restored)
	s=game.s
	check(game.world.lookup("vendor_5").p==here and Lives.greeted(s,"vendor_5"),"restore memory and position")
	time_at(1020)
	var cottage:=Stall.make(game.world.lookup("cottage_0"),s) as Stall
	check(not cottage.porch_lamp.visible,"no duplicate lamp")
	check(meet("neighbor_0").body.contains("flame") and Lane.neighbor_role(0,1020,s)=="lamp","Mina gets the light")
	game.advance(12)
	cottage.sync(s)
	check(cottage.porch_lamp.visible and Lane.neighbor_role(0,1032,s)!="lamp","hang the lantern at home")
	cottage.free()
	check(game.world.lookup("neighbor_0").p==Vector2i(-8,-22) and Lane.resident_at(0,s.minute).y>-22,"home early")
	check(meet("neighbor_0").body.contains("front step"),"memory on arrival")
	game.advance(1440-1032+480)
	check(meet("neighbor_0").body.contains("Every face"),"next morning")
	check(not Lives.greeted(s,"vendor_5"),"greeting renews")

func households() -> void:
	for i in 4:
		game.begin(1,29,1)
		var s:=game.s
		time_at(800+i)
		var id:="neighbor_"+str(i)
		var order:=Lane._order(s,i)
		check(meet(id).rows[0].id==order.id,"request still first")
		var greeting:=Lane.receipt(s,i,"visit")
		check(market.act(s,greeting)=="page:"+id and market.act(s,greeting)=="","meet "+id)
		check(market.act(s,order.id)=="","expired offer")
		s.trade({},{order.item:1})
		var delivery:=Lane._order(s,i)
		var start: Vector2i=game.world.lookup(id).p
		check(market.act(s,delivery.id)=="close" and market.act(s,delivery.id)=="","one handoff")
		check(s.social.bonds[id]==45 and meet(id).rows.size()==1,"remember neighbour")
		game.advance(1)
		check(game.world.lookup(id).p==start+Vector2i.UP,"one step home")
		game.advance(12)
		check(game.world.lookup(id).p==Lane.cottage(i)+Vector2i.DOWN*2,"early return")

func market_day() -> void:
	game.begin(1,29,1)
	var s:=game.s
	for i in 10:
		var id:="vendor_"+str(i)
		meet(id)
		var cost:=Lane.price(s,i)
		s.social.bonds[id]=80
		var offer:=Lane.receipt(s,i,"greet")
		check(market.act(s,offer)=="page:"+id,"address "+id)
		check(Lane.price(s,i)==cost-1 and market.panel(s,id).body.contains(Lives.STORIES[id][1]),"keepsake and friend rate "+id)
		check(market.act(s,Lane.receipt(s,i,"greet"))=="" and s.social.bonds[id]==100,"one greeting each day")
	game.begin(1,1927,1,null,false)
	time_at(520)
	check(game.world.lookup("vendor_5").p==Lane.at_hour(5,520),"old tavern still occupies the route")
	game.begin(1,1927,1)
	game.s.blocks[Vector2i(-5,-3)]=["wall"]
	time_at(520)
	check(game.world.lookup("vendor_5").p==Lane.at_hour(5,520),"existing construction respected")

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	game.begin(1,1927,1)
	routes("clear")
	routes("rain")
	routes("storm")
	shelters()
	lamp()
	households()
	market_day()
	print("Daily lives ",checks," checks, ",failures," failures")
	quit(int(failures>0))
