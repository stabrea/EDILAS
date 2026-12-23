extends SceneTree
## All addresses, status changes and input are fixtures. No sockets or discovery.
const PanelUI = preload("res://ui/link_panel.gd")
class MockLink extends RefCounted:
	var active := false
	var hosting := false
	var linked := false
	var address := ""
	var code := ""
	var status := ""
	var radar := {}
	var choices: Array[String] = ["0.0.0.0","192.168.0.8","10.0.0.29","203.0.113.2"]
	var requests := 0
	func addresses() -> Array[String]:
		requests+=1
		return choices

var link := MockLink.new()
var view := PanelUI.new()
var actions: Array[String] = []
var checks := 0
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		printerr("FAIL Link panel ",label)
		errors+=1

func settle() -> void:
	for i in 4:
		view.refresh()
		await process_frame

func find_button(label: String) -> Button:
	for b: Button in view.rows:
		if b.text==label: return b
	return null

func labels() -> String:
	var text := ""
	for l: Label in view.find_children("*","Label",true,false): text+=l.text+"\n"
	return text

func click(b: Button) -> void:
	if not b:
		check(false,"button missing")
		return
	if view.scroll.is_ancestor_of(b):
		view.scroll.ensure_control_visible(b)
		await settle()
	var center := b.get_global_rect().get_center()
	for down: bool in [true,false]:
		var pointer := InputEventMouseButton.new()
		pointer.button_index=MOUSE_BUTTON_LEFT
		pointer.pressed=down
		pointer.position=center
		root.push_input(pointer,true)
		await process_frame
	await settle()

func verify_bounds() -> void:
	check(view.get_rect().grow(1).encloses(view._card.get_rect()),"safe card "+str(view._card.get_rect()))
	check(view.scroll.size.y>=48,"scroll space")
	check(labels().contains("Unencrypted") and labels().contains("trusted local network"),"plain text warning")
	for b: Button in view.rows:
		check(b.size.y>=48 and b.size.x>=48,"target "+b.text)

func run() -> void:
	if not InputMap.has_action("ed_pause"): InputMap.add_action("ed_pause")
	var frame := Control.new()
	frame.size = Vector2(1280,720)
	root.add_child(frame)
	frame.add_child(view)
	view.host_requested.connect(func(ip: String)->void: actions.append("host "+ip))
	view.join_requested.connect(func(ip: String, invitation: String)->void: actions.append("join "+ip+" "+invitation))
	view.disconnect_requested.connect(func()->void: actions.append("disconnect"))
	view.resume_requested.connect(func()->void: actions.append("resume"))
	view.dismissed.connect(func()->void: actions.append("dismissed"))
	check(not view.visible,"idle offscreen")
	view.present(link)
	await settle()
	verify_bounds()
	check(actions.is_empty() and link.requests==0,"idle needs no addresses")
	await click(find_button("Host"))
	verify_bounds()
	check(actions.is_empty() and link.requests==1 and view.picker.item_count==2,"no auto-host or nonprivate options")
	view.picker.select(1)
	await click(view.submit)
	check(actions==["host 10.0.0.29"],"explicit local bind request")
	link.status="Port already in use"
	await settle()
	check(view.notice.text==link.status and view.picker.selected==1,"honest failure preserves form")
	link.active=true
	link.hosting=true
	link.address="10.0.0.29"
	link.code="629811"
	link.status="Waiting"
	await settle()
	check(labels().contains(link.code) and not view.guest_controls(),"host shares invite")
	verify_bounds()
	await click(find_button("Resume"))
	check(actions.back()=="resume" and link.active,"resume doesn't close host")
	link.linked=true
	link.code=""
	link.status="Connected"
	await settle()
	check(not labels().contains("629811"),"hide old invitation")
	await click(find_button("Disconnect"))
	check(actions.back()=="disconnect","manual disconnection")
	link.active=false
	link.hosting=false
	link.linked=false
	link.status="Disconnected"
	link.choices.clear()
	await settle()
	actions.clear()
	await click(find_button("Host"))
	check(view.submit.disabled and view.picker.disabled and actions.is_empty(),"no local address")
	await click(view.back)
	await click(find_button("Join"))
	verify_bounds()
	check(actions.is_empty() and view.submit.disabled,"no auto-join")
	view.address.text="198.51.100.1"
	view.code.text="381212"
	view._edited("")
	view._join()
	check(actions.is_empty() and view.submit.disabled,"public address rejected")
	for value: String in ["","012345","abcdef","123","-12345"]:
		check(not PanelUI._valid_code(value),"invalid invite")
	view.address.text="172.16.12.7"
	view.code.text="381212"
	view._edited("")
	check(not view.submit.disabled and actions.is_empty(),"valid input still awaits a click")
	await click(view.submit)
	check(actions==["join 172.16.12.7 381212"],"one explicit join")
	link.active=true
	link.address="172.16.12.7"
	link.status="Connecting"
	await settle()
	check(not view.guest_controls() and view.code==null,"pending guest cannot steer")
	link.linked=true
	link.status="Joined"
	await settle()
	verify_bounds()
	check(view.guest_controls() and is_instance_valid(view.radar),"ready for radar")
	var key:=InputEventKey.new()
	key.keycode=KEY_ESCAPE
	key.pressed=true
	check(view.shortcut(key) and actions.back()=="dismissed","escape leaves via owner")
	view.close()
	check(not view.guest_controls() and not view.shortcut(key),"closed cannot steer")
	check(link.active,"view never mutates link object")
	for role: String in ["guest","host","idle"]:
		link.active=role!="idle"
		link.hosting=role=="host"
		link.linked=role=="guest"
		view.present(link,2.0)
		await settle()
		verify_bounds()
	view.close()
	frame.queue_free()
	await process_frame
	print("Link panel ",checks," checks, ",errors," failures")
	quit(int(errors!=0))
