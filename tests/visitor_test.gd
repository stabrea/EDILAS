extends SceneTree
## A title-screen visitor and a host in memory. Real TCP and WebSocket
## traffic stays on loopback. No save, discovery, public relay, or DNS.
const App = preload("res://main.gd")
const Link = preload("res://multiplayer/link.gd")
const Hub = preload("res://tools/lantern/hub.gd")
const LOCAL := "127.0.0.1"

class LocalLink extends "res://multiplayer/link.gd":
	var relay_port := 0
	func via_relay(s: State, couch: Couch, server: String, offer: bool, invite: String="", _port: int=0) -> bool:
		if server!="test.example.org" or relay_port<=0:return false
		return super.via_relay(s,couch,"127.0.0.1",offer,invite,relay_port)

var app := App.new()
var visitor := LocalLink.new()
var world := App.Session.new()
var host := Link.new()
var ally := Link.Couch.new()
var hub := Hub.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL visitor ",label)

func frames(count: int, frozen := false) -> void:
	for i in count:
		OS.delay_msec(17)
		app._process(0.017)
		if hub.port: hub.poll()
		host.poll(world.s,ally,frozen)
		if hub.port: hub.poll()
		await process_frame

func enter() -> bool:
	for b: Button in app.folio.rows:
		if b.get_meta("id","")=="go:root:visitor" and b.accessibility_name=="Join a friend":
			b.pressed.emit()
			return true
	return false

func press(title: String) -> bool:
	for b: Button in app.link_panel.rows:
		if b.text==title and not b.disabled:
			b.pressed.emit()
			return true
	return false

func untouched() -> bool:
	return app.s==null and app.session.s==null and not DirAccess.dir_exists_absolute(app.archive._directory)

func escape() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	app._input(key)

func run() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"): quit(2);return
	app.testing = true
	app.lan = visitor
	root.add_child(app)
	app.set_process(false)
	app.set_physics_process(false)
	app.controls.master = 0
	app.controls.high_contrast = true
	app.field.use_3d = true
	world.begin(1,1927,1)
	await process_frame
	expect(untouched() and app._lan_available(),"empty records on a supported platform")
	app.hud._menu.records.pressed.emit()
	expect(app.stack==["root:load"] and enter(),"Records opens Join a friend")
	await frames(2)
	var panel := app.link_panel
	expect(panel.visible and app.stack==["root:load","root:visitor"] and not visitor.active,"no automatic connection")
	expect(not press("Host") and not press("Host via relay"),"join only")
	panel._choose("offer")
	panel.host_requested.emit(LOCAL)
	panel.relay_requested.emit("test.example.org",true,"")
	expect(panel._mode=="idle" and not visitor.active,"visitor cannot start a host")
	var blank := Link.new()
	expect(not blank.host(null,app.couch,LOCAL) and not blank.via_relay(null,app.couch,LOCAL,true,"",1),"both hosting paths require a record")
	expect(press("Join via relay") and panel.submit.disabled,"relay form")
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(panel._mode=="idle" and panel.visible,"system Back returns from relay form")
	expect(press("Join on this network") and panel.submit.disabled,"local form")
	escape()
	expect(panel._mode=="idle" and not visitor.active,"Escape returns from local form")
	host._loopback_port = 0
	if not host.host(world.s,ally,LOCAL):
		printerr("FAIL visitor listener")
		quit(1)
		return
	visitor._loopback_port = host._server.get_local_port()
	expect(press("Join on this network"),"reopen without hosting")
	panel.address.text = LOCAL
	panel.code.text = host.code
	panel._edited("")
	expect(not panel.submit.disabled and not visitor.active,"click required")
	panel.submit.pressed.emit()
	await frames(14,true)
	expect(panel.guest_controls() and host.linked and visitor.radar.get("paused",false),"host pause reaches a record-free guest")
	await frames(18)
	expect(visitor.radar.get("armed",false) and panel.pad.radar._contrast,"controls armed and contrast applied")
	Input.action_press("ed_right")
	Input.action_press("ed_attack")
	await frames(8)
	Input.action_release("ed_right")
	Input.action_release("ed_attack")
	expect(ally._axis.x>0 and ally._shot and untouched(),"keyboard commands reach the host without starting a record")
	var finger := InputEventScreenTouch.new()
	finger.index = 6
	finger.pressed = true
	finger.position = panel.pad.get_global_transform_with_canvas()*panel.pad.mend_box.get_center()
	app._input(finger)
	finger.pressed = false
	app._input(finger)
	await frames(7)
	expect(ally._heal,"touch mend reaches host")
	expect(press("Leave"),"leave button")
	await frames(8)
	expect(not host.active and not visitor.active and not ally.enabled and not panel.visible,"leave stops both peers")
	expect(app.stack==["root:load"] and untouched(),"Records returns without a save")
	app.controls.reduced = true
	if not hub.start():
		printerr("FAIL visitor hub")
		quit(1)
		return
	visitor.relay_port = hub.port
	expect(host.via_relay(world.s,ally,LOCAL,true,"",hub.port),"loopback relay host")
	await frames(15,true)
	expect(Link.Route.valid_ticket(host.code) and enter() and press("Join via relay"),"fresh invitation")
	panel.address.text = "test.example.org"
	panel.code.text = host.code
	panel._edited("")
	panel.submit.pressed.emit()
	await frames(24)
	expect(panel.guest_controls() and host.linked and visitor._owner==0 and untouched(),"relay accepts a guest without an owner")
	expect(panel.pad.radar._reduced and panel.pad.radar.relief==null,"reduced fallback follows settings")
	Input.action_press("ed_up")
	await frames(9)
	Input.action_release("ed_up")
	expect(ally._axis.y<0,"relay steering")
	escape()
	await frames(12)
	expect(app.stack==["root:load"] and not visitor.active and not host.active,"Escape leaves relay")
	app._back()
	await process_frame
	expect(app.stack.is_empty() and app.hud.visible and untouched(),"return to title without creating a record")
	host.stop()
	visitor.stop()
	hub.stop()
	await app.music.shutdown()
	app.queue_free()
	await process_frame
	print("Visitor ",checks," checks, ",failures," failures")
	quit(int(failures!=0))
