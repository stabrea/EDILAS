extends SceneTree
## Verify interactions between the outdoor well, blue bowl, cistern, healing
## receipt, generated terrain, passage of time and an actual slot round-trip.
const Session = preload("res://core/session.gd")
const State = preload("res://core/state.gd")
const Archive = preload("res://core/archive.gd")
const Water = preload("res://journey/waterworks.gd")
const Bath = preload("res://journey/bath.gd")
const Pressure = preload("res://journey/pressure.gd")
const Room = preload("res://pilgrimage3d/bathhouse.gd")
var game:=Session.new()
var errors:=0
var checks:=0

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		errors+=1
		printerr("FAIL life ",what)

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	run.call_deferred()

func setup()->State:
	game.begin(1,1927,1)
	var s:=game.s
	s.pos=Vector2(3,2)
	game.interact(game.world.lookup("well"))
	game.water.act(s,"pail:draw:0")
	game.water.act(s,"pail:sip:1")
	check(Water.amount(s)==7,"one ladle consumed")
	game.move_to("room","home",0,1,Vector2(-4,-2))
	return s

func bath_action(op:String)->String:
	var s:=game.s
	var packet:="bath:%s:%d"%[op,int(Bath.read(s).rev)]
	return game.modules.bath.act(s,packet)

func remaining(s:State)->int:
	var d:=Bath.read(s)
	return int(d.tank)*Water.CAPACITY+int(d.get("remainder",0))

func shower_preserves(store_basin:bool)->void:
	var s:=setup()
	if store_basin: game.water.act(s,"pail:pour:2")
	check(game.back_room(),"washroom")
	s.pos=Vector2(-4,-1)
	s.weather="rain"
	check(bath_action("rain")=="close","collect")
	s.pos=Vector2(0,-2)
	s.hp=70.
	check(bath_action("shower")=="close" and s.hp==78.,"reward")
	check(Water.amount(s)==7,"shower cannot refill "+("basin" if store_basin else "pail"))
	s.elapsed+=3.
	game.leave()
	if store_basin:
		game.water.act(s,"pail:wash:%d"%Water._record(s).rev)
		check(s.hp==78. and Water.stage(s)==Water.EMPTY,"shared health cap")
	else:
		game.move_to("field","",0,1,Vector2(3,2))
		s.stamina=48.
		var old:=s.stamina
		game.water.act(s,"pail:sip:%d"%Water._record(s).rev)
		check(s.stamina==old and Water.amount(s)==7,"no second sip")

func cistern()->void:
	var s:=setup()
	check(game.back_room(),"enter cistern")
	s.pos=Vector2(-4,-1)
	check(bath_action("bucket")=="close" and Water.amount(s)==0,"transfer")
	check(remaining(s)==7,"seven ladles transferred")
	var visual:=Room.new()
	root.add_child(visual)
	visual.sync(s,true)
	check(is_equal_approx(visual._float.position.y,.085+.52*7./8.),"waterline follows remaining volume")
	visual.queue_free()
	var db:=Archive.new("life_probe",true)
	check(db.write(s),"write settled volume")
	var reloaded:=db.read_slot(1)
	check(reloaded!=null and remaining(reloaded)==7,"fraction survives restart")
	if reloaded==null:return
	game.restore(reloaded)
	s=game.s
	s.pos=Vector2(0,-2)
	check(bath_action("shower")=="" and remaining(s)==7,"eight needed for shower")
	s.pos=Vector2(-4,-1)
	s.weather="rain"
	check(bath_action("rain")=="close" and remaining(s)==15,"rain adds eight")
	check(bath_action("rain")=="" and remaining(s)==15,"no repeated rain")
	# A nearly full cistern cannot silently consume a carried pail.
	s.flags[Water.LEDGER]={"step":Water.CARRY,"day":0,"rev":4,"ladles":8}
	check(bath_action("bucket")=="" and Water.amount(s)==8 and remaining(s)==15,"no dropped overflow")
	game.advance(1440)
	s.weather="storm"
	check(bath_action("rain")=="close" and remaining(s)==16,"gutter stops when tank full")
	s.pos=Vector2(0,-2)
	check(bath_action("shower")=="close" and remaining(s)==8,"spend eight once")
	s.flags[Bath.STORE]={"rev":2,"tank":1,"rain":0,"herbs":0,"linen":0}
	check(remaining(s)==8,"old whole measures")
	s.flags[Bath.STORE].remainder="bad"
	check(int(Bath.read(s).get("remainder",0))==0,"bad residual ignored")

func wet_ground()->void:
	game.begin(1,1927,1)
	var s:=game.s
	s.unlocked=1
	s.bag.herb=2
	s.bag.crystal=1
	var found:=false
	for x in range(30,55):
		for y in range(-15,16):
			var p:=Vector2i(x,y)
			var t:=s.tile(p)
			if t.region!=1 or not t.get("swimmable",false):continue
			s.pos=p
			s.region=t.region
			var old:=s.bag.duplicate()
			check(not Pressure.ward_error(s).is_empty(),"swimming warning")
			check(not Pressure.plant(s) and s.bag==old and s.flags.eco.wards.is_empty(),"sprout cannot root in open water")
			found=true
			break
		if found:break
	check(found,"swimmable Rotwood water found")
	s.flags.eco.wards.clear()
	s.bag.herb=2
	s.bag.crystal=1
	for x in range(30,55):
		var p:=Vector2i(x,0)
		var t:=s.tile(p)
		if t.region==1 and not t.solid and t.ground!="water":
			s.pos=p
			check(Pressure.plant(s),"dry ground accepts ward")
			game.advance(1440*2)
			check(Pressure.ward_at(s,p),"active after two midnights")
			game.advance(1440)
			check(not Pressure.ward_at(s,p),"fades on third midnight")
			return
	check(false,"no dry ground for control")

func at_midnight()->void:
	const Orchard=preload("res://journey/orchard.gd")
	const tree:=Vector2i(-10,6)
	const pond:=Vector2i(4,6)
	game.begin(1,1927,1)
	var s:=game.s
	s.minute=1438
	s.pos=Vector2(-9,6)
	Orchard.pluck(s,tree)
	check(s.count("apple")==3 and not Orchard.ripe(s,tree),"late harvest consumed once")
	s.pos=Vector2(4,5)
	check(game.eco.gather(s,pond,"fish")=="go:eco:fish","late cast")
	var ticket:String=game.eco.panel(s,"fish").rows[0].id
	game.eco.act(s,ticket)
	game.advance(1)
	check(not s.flags.eco.cast.is_empty() and not Orchard.ripe(s,tree),"still one day at 23:59")
	check(game.eco.panel(s,"fish").rows.back().detail.contains("midnight"),"clock warning")
	game.advance(1)
	check(s.day==2 and s.minute==0 and s.weather==Pressure.forecast(s.seed_value,2),"midnight weather")
	check(s.flags.eco.cast.is_empty() and game.eco.act(s,ticket)=="close" and s.count("fish")==0,"expired line never pays")
	check(Orchard.ripe(s,tree),"fruit at midnight")
	game.move_to("room","home",0,1,Vector2(-4,-2))
	game.rest()
	check(s.day==2 and s.minute==420,"rest after midnight does not add an extra day")

func run()->void:
	at_midnight()
	shower_preserves(false)
	shower_preserves(true)
	cistern()
	wet_ground()
	await process_frame
	print("Life logic ",checks," checks, ",errors," failures")
	quit(int(errors>0))
