extends SceneTree
## Real WebSocket frames between two in-memory campaigns, on loopback only.
const Link=preload("res://multiplayer/link.gd")
const Hub=preload("res://tools/lantern/hub.gd")
const Field=preload("res://view/field.gd")
const Game=preload("res://core/session.gd")
const Ally=preload("res://multiplayer/couch.gd")
const Foes=preload("res://combat/encounters.gd")
const LOCAL:="127.0.0.1"
var host:=Link.new()
var guest:=Link.new()
var a:=Game.new()
var b:=Game.new()
var helper:=Ally.new()
var spare:=Ally.new()
var field:=Field.new()
var relay:=Hub.new()
var total:=0
var failed:=0

func _initialize()->void:
	play.call_deferred()

func check(ok:bool,message:String)->void:
	total+=1
	if not ok:
		failed+=1
		printerr("FAIL relay ",message," | ",host.status," | ",guest.status)

func frames(n:int,move:=Vector2.ZERO,shoot:=false,heal:=false,frozen:=false)->void:
	for i in n:
		OS.delay_msec(16)
		guest.feed(move,shoot,heal)
		guest.poll(b.s,spare,true)
		relay.poll()
		host.poll(a.s,helper,frozen)
		relay.poll()
		if not frozen:
			a.s.elapsed+=1.0/60
			helper.step(a.s,field,1.0/60)
		await process_frame

func play()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	root.add_child(field)
	a.begin(1,1927,1)
	b.begin(2,24111,0)
	field.use_3d=true
	field.bind(a.world,null,a.combat,a.craft,a.puzzle,a.cache_collected)
	field.refresh(a.s,{},"",Vector2i.ZERO,true,false)
	await process_frame
	for domain:String in ["","-test.example","localhost","name.example:999","user@service.org","ws://demo.org","192.168.0.1","domain.com/path","server.","bad.1","s.e","two..example","my.test?query","<x>.test"]:
		check(not Link.Route.valid_domain(domain),"reject "+domain)
	check(Link.Route.valid_domain("play.example.org"),"valid DNS")
	check(not host.via_relay(a.s,helper,"http://127.0.0.1",true),"never dial plain remote")
	check(not guest.via_relay(b.s,spare,LOCAL,false,"not-enough",12),"invalid code")
	if not relay.start():printerr("FAIL no loopback listener");quit(1);return
	check(host.via_relay(a.s,helper,LOCAL,true,"",relay.port),"offer")
	await frames(15,Vector2.ZERO,false,false,true)
	var ticket:=host.code
	check(Link.Route.valid_ticket(ticket) and not host.linked and not helper.enabled,"private invitation")
	check(guest.via_relay(b.s,spare,LOCAL,false,"0".repeat(32),relay.port),"bad token request")
	await frames(10,Vector2.ZERO,false,false,true)
	check(not guest.active and host.active and host.code==ticket,"wrong ticket leaves host")
	var original:=var_to_bytes([b.s.bag,b.s.flags,b.s.hp,b.s.gold,b.s.pos,b.s.slot,b.s.seed_value])
	check(guest.via_relay(b.s,spare,LOCAL,false,ticket,relay.port),"join")
	await frames(19,Vector2.RIGHT,true,true,true)
	check(host.linked and guest.linked and helper.remote_control,"pair two real clients")
	check(host.code=="" and guest.code=="" and host.route.ticket=="","single use secrets discarded")
	check(guest.radar.get("paused",false) and not guest.radar.get("armed",true),"park while host handles menu")
	var origin:=helper.pos
	await frames(10,Vector2.RIGHT,true,true)
	check(helper.pos==origin and not host._armed,"no buffered guest input")
	await frames(13)
	check(host._armed and guest.radar.get("armed",false),"neutral rearms")
	await frames(13,Vector2.RIGHT)
	check(helper.pos.distance_to(origin)>0.25 and a.s.pos==Vector2.ZERO,"guest steers independently")
	check(guest.radar.get("cells",[]).size()==81 and not guest.radar.has("inventory"),"minimal local map")
	a.s.hp=72
	await frames(15,Vector2.ZERO,false,true)
	check(a.s.hp==79 and guest.radar.get("cooldown",0)>0,"mend lands once")
	a.move_to("dungeon","dungeon0",0,1)
	await frames(6)
	var mob:=Foes.create(a.s,"test",a.s.pos,0,"Green Slime")
	mob.active=true
	var hp:=float(mob.hp)
	a.s.battle.mobs=[mob]
	await frames(6,Vector2.ZERO,true)
	await frames(24)
	check(mob.hp==hp-5 and guest.radar.get("threats",[]).size()==1,"one spell after windup")
	check(original==var_to_bytes([b.s.bag,b.s.flags,b.s.hp,b.s.gold,b.s.pos,b.s.slot,b.s.seed_value]),"guest record unchanged")
	await frames(8,Vector2.LEFT)
	await frames(9,Vector2.ZERO,false,false,true)
	check(helper._axis.is_zero_approx() and not host._armed,"pause clears steering")
	guest.stop()
	await frames(10)
	check(not host.active and not helper.remote_control,"disconnect returns to solo")
	check(guest.via_relay(b.s,spare,LOCAL,false,ticket,relay.port),"reuse attempt")
	await frames(8)
	check(not guest.active,"spent ticket rejected")
	check(host.via_relay(a.s,helper,LOCAL,true,"",relay.port),"reopen")
	await frames(12)
	check(host.code!=ticket and Link.Route.valid_ticket(host.code),"fresh code")
	host.poll(b.s,helper,false)
	check(not host.active and not helper.enabled,"owner swap aborts")
	relay.stop()
	host.stop()
	guest.stop()
	field.queue_free()
	await process_frame
	print("Lantern relay ",total," checks ",failed," failures")
	quit(1 if failed else 0)
