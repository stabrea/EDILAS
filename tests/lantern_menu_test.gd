extends SceneTree
## No live service. Test the route selector with a local peer and a simulated handset.
const LinkPanel=preload("res://ui/link_panel.gd")
const Host=preload("res://tools/lantern/hub.gd")
const Link=preload("res://multiplayer/link.gd")
const Couch=preload("res://multiplayer/couch.gd")
const Session=preload("res://core/session.gd")
const Controls=preload("res://ui/controls.gd")
var app:=LinkPanel.new()
var host:=Link.new()
var other:=Link.new()
var c:=Couch.new()
var guest:=Couch.new()
var a:=Session.new()
var b:=Session.new()
var hub:=Host.new()
var controls:=Controls.new()
var requests:=0
var errors:=0
var tests:=0

func _initialize()->void:
	go.call_deferred()

func check(ok:bool,label:String)->void:
	tests+=1
	if not ok:
		errors+=1
		printerr("FAIL panel ",label)

func frame(n:int=3)->void:
	for i in n:
		host.poll(a.s,c,true)
		other.poll(b.s,guest,true)
		hub.poll()
		app.refresh()
		await process_frame

func press(value:String)->void:
	for btn:Button in app.rows:
		if btn.text==value and not btn.disabled:
			btn.pressed.emit()
			await frame()
			return
	check(false,"button missing "+value)

func request(server:String,offer:bool,token:String)->void:
	requests+=1
	check(server=="play.example.org","normalised input")
	check(host.via_relay(a.s,c,"127.0.0.1",offer,token,hub.port),"test endpoint only")

func go()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	if not hub.start():printerr("FAIL relay port");quit(1);return
	a.begin(1,1927,1)
	b.begin(2,302,0)
	var full:=Control.new()
	full.size=Vector2(812,375)
	root.add_child(full)
	full.add_child(app)
	controls.touch=true
	app.relay_requested.connect(request)
	app.disconnect_requested.connect(func()->void:host.stop())
	app.present(host,1.0,controls)
	await frame()
	await press("Use a private relay")
	await press("Join via relay")
	check(requests==0 and not host.active and app.submit.disabled,"menu is offline by default")
	app.address.text="play.example.org"
	app.code.text="acbd"
	app._edited("")
	check(app.submit.disabled,"wrong length")
	app.code.text="Q".repeat(32)
	app._edited("")
	check(app.submit.disabled,"hex only")
	app.code.text="AF".repeat(16)
	app._edited("")
	check(not app.submit.disabled and requests==0,"explicit join only")
	app._back()
	await frame()
	await press("Host via relay")
	check(not is_instance_valid(app.code),"no recycled key")
	app.address.text="example.org:444"
	app._edited("")
	check(app.submit.disabled,"ports rejected")
	app.address.text="Play.Example.Org"
	app._edited("")
	check(not app.submit.disabled,"valid form")
	app.submit.pressed.emit()
	await frame(25)
	check(requests==1 and host.active and host.hosting,"one request")
	check(Link.Route.valid_ticket(host.code) and app._mode=="host","invite ready")
	check(app.get_rect().grow(1).encloses(app._card.get_rect()),"safe bounds")
	check(other.via_relay(b.s,guest,"127.0.0.1",false,host.code,hub.port),"guest connects")
	await frame(30)
	check(host.linked and other.linked and app._mode=="playing","host mode")
	check(host.code=="" and not app.guest_controls(),"ticket retired")
	await press("Disconnect")
	await frame(12)
	check(not host.active and not other.active and not c.enabled,"clean disconnect")
	app.close()
	host.stop()
	other.stop()
	hub.stop()
	full.queue_free()
	await process_frame
	print("Relay menu ",tests," checks ",errors," failures")
	quit(1 if errors else 0)
