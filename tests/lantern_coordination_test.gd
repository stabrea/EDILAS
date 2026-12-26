extends SceneTree
## One real direct guest and one loopback relay guest. Never touch the clipboard,
## resolve a server name, read a real campaign, or open a public interface.
const Link = preload("res://multiplayer/link.gd")
const Session = preload("res://core/session.gd")
const LinkPanel = preload("res://ui/link_panel.gd")
const Field = preload("res://view/field.gd")
const Foes = preload("res://combat/encounters.gd")
const Hub = preload("res://tools/lantern/hub.gd")
const LOOP := "127.0.0.1"
var host := Link.new()
var guest := Link.new()
var world := Session.new()
var ally := Link.Couch.new()
var spare := Link.Couch.new()
var spectator := LinkPanel.new()
var inviter := LinkPanel.new()
var field := Field.new()
var hub := Hub.new()
var checks := 0
var errors := 0
var requests := 0
var wall := false

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		printerr("FAIL lantern coordination ",label)

func blocked(p: Vector2i) -> bool:
	return wall and p.x==1

func join_lan(server: String, digits: String) -> void:
	if server!=LOOP: return
	requests += 1
	expect(guest.join(server,digits),"join accepted on loopback")

func join_relay(server: String, offer: bool, ticket: String) -> void:
	if server!="hub.example.org" or offer: return
	requests += 1
	expect(guest.via_relay(null,spare,LOOP,false,ticket,hub.port),"test relay guest")

func frames(n: int, paused := false, mend := false) -> void:
	for i in n:
		guest.feed(Vector2.ZERO,false,mend)
		OS.delay_msec(17)
		guest.poll(null,spare,false)
		if host.route:hub.poll()
		host.poll(world.s,ally,paused)
		if host.route:hub.poll()
		if not paused:
			world.s.elapsed += 1.0/60
			ally.step(world.s,field,1.0/60)
		spectator.refresh()
		inviter.refresh()
		await process_frame

func invalid() -> void:
	for text: String in ["","EDILAS LAN 127.0.0.1 012345","EDILAS LAN 192.168.2.312 194921","EDILAS LAN 203.0.113.10 138219",
			"EDILAS LAN 10.0.0.2 111111 extra","EDILAS LAN 10.0.0.1/ 321897","EDILAS RELAY example.org:441 "+"1".repeat(32),
			"EDILAS RELAY https://host.example "+"e".repeat(32),"EDILAS RELAY game.example "+"h".repeat(32)," ".repeat(350)+"EDILAS LAN 192.168.1.2 123456"]:
		expect(LinkPanel.parse_invitation(text,false).is_empty() and LinkPanel.parse_invitation(text,true).is_empty(),"reject malformed or public LAN invitations")
	expect(LinkPanel.parse_invitation("EDILAS LAN 10.0.0.1 123456",false).size()==2,"LAN address valid")
	expect(LinkPanel.parse_invitation("EDILAS LAN 10.0.0.1 123456",true).is_empty(),"wrong channel")

func cues() -> void:
	var s := world.s
	var board := spectator.pad.radar
	expect(board._mend()=="HP full","full HP before tapping")
	world.move_to("dungeon","dungeon0",0,1)
	s.block_fn = blocked
	s.pos = Vector2.ZERO
	s.hp = 72
	s.battle.mobs.clear()
	await frames(8)
	ally.pos=Vector2(3,0)
	await frames(9)
	expect(board._mend()=="Move closer" and board._aid()==Link.Aid.FAR,"range hint on live survey")
	ally.pos=Vector2(2,0)
	wall=true
	await frames(9)
	expect(board._mend()=="Clear the path" and board._aid()==Link.Aid.COVER,"cover hint on live survey")
	wall=false
	await frames(8)
	expect(board._aid()==Link.Aid.READY and s.hp==72 and guest.radar.cooldown==0,"advice does not spend Mend")
	await frames(11,false,true)
	expect(s.hp==79 and board._mend().ends_with("s") and board._aid()==-1,"cooldown wins over readiness")
	var first := Foes.create(s,"test1",Vector2(1,0),0,"Green Slime")
	first.active=true
	first.tell=0.8
	first.tell_total=0.9
	var second := Foes.create(s,"test2",Vector2(2,2),0,"Green Slime")
	second.active=true
	second.tell=0.45
	second.tell_total=0.9
	second.line=true
	s.battle.mobs=[first,second]
	await frames(8)
	var tip := board._warning()
	expect(tip.get("slot")==1 and tip.get("label")=="Charge" and absf(tip.get("remaining",0.0)-0.5)<0.005,"earliest windup first")
	expect(board.accessibility_description.contains("Charge incoming"),"warning described")
	board.configure(true,true,2.0)
	board.custom_minimum_size=Vector2.ZERO
	board.size=Vector2(166,108)
	expect(board._warning()==tip and not board.relief,"flat path keeps ring")
	second.tell=0.12
	await frames(8)
	expect(board._warning().get("remaining",1.0)<0.14,"ring follows host windup")
	second.stun=0.9
	first.role="slam"
	await frames(8)
	expect(board._warning().get("slot")==0 and board._warning().get("label")=="Slam","stun removes previous tell")
	var data := host._survey(s)
	expect(data.size()==152 and guest._command().size()==16,"legacy packet sizes")
	# An old host sends a zero tail. Unknown extensions or absent slots
	# cannot create a warning or fail an otherwise useful survey.
	for mutation: int in 5:
		var reader := Link.new()
		var packet := data.duplicate()
		packet.encode_u32(4,1)
		match mutation:
			0:
				for i in range(Link.CUE,152):packet[i]=0
			1:packet[Link.CUE]=255
			2:packet[Link.CUE+2]=9
			3:packet[Link.CUE+3]=255
			4:packet[Link.CUE+4]=0
		expect(reader._receive(packet,null) and not reader.radar.has("warning") and reader.radar.threats.size()==2,"skip optional warning %d"%mutation)
	board.sync(guest.radar,true,true)
	expect(board._warning().is_empty() and board._aid()==-1,"stalled survey hides cues")
	await frames(9,true)
	expect(board._warning().is_empty() and not guest.radar.has("aid"),"paused host hides cues")
	await frames(12)
	first.tell=0
	second.tell=0
	await frames(7)
	expect(board._warning().is_empty(),"finished attacks clear")

func run() -> void:
	invalid()
	root.add_child(field)
	field.use_3d=true
	root.add_child(inviter)
	root.add_child(spectator)
	world.begin(1,1927,1)
	host._loopback_port=0
	if not host.host(world.s,ally,LOOP):
		printerr("FAIL local host")
		quit(1)
		return
	inviter.present(host,1.5)
	spectator.present(guest,1.5,null,true)
	spectator.join_requested.connect(join_lan)
	spectator.relay_requested.connect(join_relay)
	guest._loopback_port=host._server.get_local_port()
	spectator._choose("request")
	var invite := inviter._invitation()
	expect(inviter._expiry.text.begins_with("Expires in") and host.invitation_seconds()>115,"host sees time remaining")
	host._start -= 30000
	inviter.refresh()
	expect(host.invitation_seconds()<=90 and inviter._expiry.text.begins_with("Expires in 1:"),"countdown updates on refresh")
	expect(spectator._fill_invitation(invite) and spectator.address.text==LOOP and spectator.code.secret and not spectator.submit.disabled,"private LAN form filled")
	expect(not spectator._fill_invitation("bad") and spectator.code.text==host.code,"bad paste preserves typed value")
	expect(requests==0 and not guest.active,"paste does not dial")
	spectator.submit.pressed.emit()
	await frames(18)
	expect(requests==1 and host.linked and guest.linked and spectator.guest_controls(),"one explicit join")
	expect(inviter._invitation()=="" and inviter._expiry==null and host.invitation_seconds()==0,"ticket retired")
	if guest.linked:await cues()
	guest.stop()
	host.stop()
	inviter.refresh()
	spectator.refresh()
	if hub.start():
		expect(host.via_relay(world.s,ally,LOOP,true,"",hub.port),"create relay invitation")
		await frames(13)
		spectator._choose("join_online")
		var relay_text := "EDILAS RELAY hub.example.org "+host.code
		expect(spectator._fill_invitation(relay_text) and spectator.code.secret,"masked relay ticket")
		expect(requests==1 and not guest.active,"relay still awaits user")
		spectator.submit.pressed.emit()
		await frames(24)
		expect(requests==2 and host.linked and guest.linked and spectator.guest_controls(),"explicit relay join")
		# Rejoining the same pilgrim must not clear the host's cooldown.
		expect(guest.radar.cooldown>0 and not guest.radar.has("aid"),"same-campaign cooldown retained after switching transports")
		world.s.elapsed += 13.0
		world.s.battle.mobs[0].tell=0.42
		await frames(12)
		expect(guest.radar.get("aid")==Link.Aid.READY and guest.radar.get("warning",{}).get("slot")==0,"relay carries new cues")
		guest.stop()
		host.stop()
		hub.stop()
	else:expect(false,"relay starts")
	inviter.close()
	spectator.close()
	inviter.queue_free()
	spectator.queue_free()
	field.queue_free()
	await process_frame
	print("Lantern coordination ",checks," checks, ",errors," failures")
	quit(int(errors!=0))
