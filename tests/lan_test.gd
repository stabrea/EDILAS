extends SceneTree
## Two real peers on loopback only. The campaign stays in memory.
const Link = preload("res://multiplayer/link.gd")
const Radar = preload("res://multiplayer/link_radar.gd")
const Couch = preload("res://multiplayer/couch.gd")
const Field = preload("res://view/field.gd")
const Session = preload("res://core/session.gd")
const Foes = preload("res://combat/encounters.gd")
const LOCAL := "127.0.0.1"
var host := Link.new()
var guest := Link.new()
var ally := Couch.new()
var field := Field.new()
var game := Session.new()
var radar := Radar.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, msg: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL two players ",msg)

func send_frames(count: int, axis:=Vector2.ZERO,cast:=false,mend:=false,frozen:=false) -> void:
	for i in count:
		guest.feed(axis,cast,mend)
		# Exercise actual packet pacing even when headless rendering is uncapped.
		OS.delay_msec(20)
		guest.poll(null,null,false)
		host.poll(game.s,ally,frozen)
		if not frozen:
			game.s.elapsed += 1.0/60
			ally.step(game.s,field,1.0/60)
		radar.sync(guest.radar)
		await process_frame

func run() -> void:
	root.add_child(field)
	root.add_child(radar)
	radar.size = Vector2(420,268)
	field.use_3d = true
	game.begin(1,1927,1)
	var s := game.s
	field.bind(game.world,null,game.combat,game.craft,game.puzzle,game.cache_collected)
	field.refresh(s,{},"",Vector2i.ZERO,true,false)
	await process_frame
	expect(not host.active and not guest.active and not ally.enabled,"off by default")
	for ip: String in ["0.0.0.0","example.com","2001:db8::1","169.254.30.3","172.32.0.2","192.168.1.255","10.1.0.0","192.168.01.1","localhost","*","127.0.0.2"]:
		expect(not Link.private_ip(ip),"reject "+ip)
	for ip: String in [LOCAL,"192.168.1.23","172.16.0.1","172.31.6.5","10.6.2.3"]:
		expect(Link.private_ip(ip),"recognise "+ip)
	expect(not guest.join(LOCAL,"abc123") and not guest.active,"bad invite format")
	expect(not guest.join("not.a.host","123456") and not guest.active,"no DNS")
	var before := var_to_bytes([s.gold,s.pos,s.flags,s.xp,s.bag,s.hp,s.mark])
	host._loopback_port = 0
	if not host.host(s,ally,LOCAL):
		printerr("FAIL loopback listener ", host.status)
		quit(1)
		return
	guest._loopback_port = host._server.get_local_port()
	expect(host.code.length()==6 and not host.linked and not ally.enabled,"waiting host")
	var wrong := "234567" if host.code=="123456" else "123456"
	expect(guest.join(LOCAL,wrong),"new peer")
	await send_frames(10,Vector2.RIGHT,true,true,true)
	expect(not host.linked and host.active and not guest.active and not ally.enabled,"mistyped invite rejected")
	expect(guest.join(LOCAL,host.code),"correct code")
	await send_frames(9,Vector2.RIGHT,true,true,true)
	expect(host.linked and guest.linked and ally.enabled and ally.remote_control,"two peers")
	expect(guest.radar.get("paused",false),"host menu suspends play")
	expect(before==var_to_bytes([s.gold,s.pos,s.flags,s.xp,s.bag,s.hp,s.mark]),"join cannot edit world or pilot")
	var first := ally.pos
	await send_frames(6,Vector2.RIGHT,true,true,false)
	expect(ally.pos==first,"release to arm input after pause")
	await send_frames(4)
	await send_frames(9,Vector2.RIGHT)
	expect(ally.pos.distance_to(first)>0.2 and s.pos==Vector2.ZERO,"guest steers alone")
	expect(guest.radar.get("cells",[]).size()==81 and (guest.radar.spirit-guest.radar.pilot).length()>0.4,"live survey")
	expect(not guest.radar.has("bag") and not guest.radar.has("seed"),"minimal projection")
	s.hp=72
	await send_frames(8,Vector2.ZERO,false,true)
	expect(s.hp==79 and guest.radar.get("cooldown",0)>0,"healing and recovery shown")
	await send_frames(4,Vector2.ZERO,false,true)
	expect(s.hp==79,"cooldown held")
	game.move_to("dungeon","dungeon0",0,1)
	await send_frames(4)
	var mob := Foes.create(s,"dungeon0/1/0/0/2/0",s.pos,0,"Green Slime")
	mob.active=true
	var health := float(mob.hp)
	s.battle.mobs=[mob]
	await send_frames(8,Vector2.ZERO,true)
	expect(mob.hp==health and ally._wind>0,"remote cast has windup")
	await send_frames(17)
	expect(mob.hp==health-5 and guest.radar.get("threats",[]).size()==1,"one impact, enemy on survey")
	await send_frames(6,Vector2.LEFT)
	host._last = Time.get_ticks_msec()-Link.IDLE_MS-2
	host.poll(s,ally,false)
	expect(ally._axis.is_zero_approx() and not host._armed,"idle inputs released")
	await send_frames(4)
	if DisplayServer.get_name()!="headless" and OS.get_user_data_dir().contains("EDILAS_QA_") and "--capture" in OS.get_cmdline_user_args():
		field.refresh(s,{},"",Vector2i.ZERO,true,false)
		ally.draw(s,field,false)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://evidence/guest-radar.png")
	var host_end:=host._goodbye()
	var guest_end:=guest._goodbye()
	expect(host_end.size()==Link.SURVEY and guest_end.size()==Link.COMMAND,"complete farewell frames")
	expect(host_end.decode_u32(0)==Link.GOODBYE and host_end.decode_u32(4)==host._serial+1,"host farewell follows last survey")
	expect(guest_end.decode_u32(0)==Link.GOODBYE and guest_end.decode_u32(4)==guest._serial+1,"guest farewell follows last input")
	expect(host.active and guest.active and host.linked and guest.linked,"constructing a packet does not disconnect")
	var invalid := PackedByteArray()
	invalid.resize(Link.COMMAND)
	invalid.encode_u32(0,Link.MAGIC)
	invalid.encode_u32(4,host._incoming+1)
	invalid[14]=5
	expect(not host._receive(invalid,s),"no extra button bits")
	expect(not host._receive(invalid,s),"no duplicate sequence")
	expect(not host._receive(PackedByteArray([1,2]),s),"reject wrong length")
	host._last = Time.get_ticks_msec()-Link.LOST_MS-5
	host.poll(s,ally,false)
	expect(not host.active and not ally.enabled and not ally.remote_control,"disconnect on stale link")
	await send_frames(7)
	expect(not guest.linked and not guest.active,"guest learns link closed")
	guest.stop()
	host.stop()
	expect(not host.active and host.code=="" and host.radar.is_empty(),"close clears session")
	if host.host(s,ally,LOCAL):
		guest._loopback_port = host._server.get_local_port()
		expect(guest.join(LOCAL,host.code),"new connection")
		await send_frames(8)
		expect(ally.remote_control,"listener reusable")
		guest.stop()
		await send_frames(6)
		expect(not host.active and not ally.enabled,"guest departure restores solo")
	else:
		expect(false,"second lobby "+host.status)
	host.stop()
	guest.stop()
	field.queue_free()
	radar.queue_free()
	for i in 3: await process_frame
	await _panel()
	print("Lantern LAN ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func _panel() -> void:
	var app := preload("res://main.gd").new()
	app.testing=true
	root.add_child(app)
	await process_frame
	if not app.archive._directory.begins_with("user://test_%d_"%OS.get_process_id()):
		printerr("FAIL expected a disposable controller")
		quit(1)
		return
	app.set_physics_process(false)
	app.set_process(false)
	app.field.use_3d=true
	app.controls.master=0.0
	app.session.begin(1,1927,1)
	app._activate()
	app._open("root:pause")
	app._select("page:systems")
	var offered := app.folio.rows.any(func(b: Button)->bool:return b.get_meta("id","")=="go:root:link")
	expect(offered==app._lan_available(),"platform gate")
	if offered:
		app._select("go:root:link")
		expect(app.link_panel.visible and app.paused(),"link panel owns input")
		app.lan._loopback_port=0
		app.link_panel.host_requested.emit(LOCAL)
		if app.lan.active:
			guest._loopback_port=app.lan._server.get_local_port()
			expect(guest.join(LOCAL,app.lan.code),"host signal starts loopback")
			for i in 7:
				OS.delay_msec(20)
				app._process(0.02)
				guest.poll(null,null,false)
				await process_frame
			expect(guest.linked and app.couch.remote_control and app.paused(),"host menu connection")
			app._resume()
			expect(app.lan.active and not app.link_panel.visible,"resume keeps host")
			app._open("root:pause")
			app._select("go:root:link")
			app.link_panel.disconnect_requested.emit()
			expect(not app.lan.active and not app.couch.enabled,"owner disconnect from menu")
		else:
			expect(false,"host signal")
		guest.stop()
		app._resume()
		app._open("root:pause")
		app._select("page:systems")
		app._select("go:root:link")
		var home := app.s.pos
		if host.host(game.s,ally,LOCAL):
			app.lan._loopback_port=host._server.get_local_port()
			app.link_panel.join_requested.emit(LOCAL,host.code)
			for i in 19:
				if i==8: Input.action_press("ed_up")
				OS.delay_msec(20)
				app._process(0.02)
				host.poll(game.s,ally,false)
				await process_frame
			Input.action_release("ed_up")
			expect(host.linked and app.link_panel.guest_controls() and not app.lan.radar.is_empty(),"guest signal and radar")
			expect(ally._axis.y<0.0 and app.s.pos==home and app.paused(),"guest moves only the host lantern")
			app._back()
			expect(not app.lan.active and not app.link_panel.visible,"guest departure")
		else:
			expect(false,"loopback rebind")
		host.stop()
		expect(not app.archive.occupied(1),"no record writes")
	await app.music.shutdown()
	app.queue_free()
	for i in 3: await process_frame
