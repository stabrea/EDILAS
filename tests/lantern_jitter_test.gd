extends SceneTree
## Synthetic display timing plus an interrupted loopback guest. No world on the guest.
const Radar = preload("res://multiplayer/link_radar.gd")
const Link = preload("res://multiplayer/link.gd")
const PanelUI = preload("res://ui/link_panel.gd")
const Session = preload("res://core/session.gd")
var host := Link.new()
var guest := Link.new()
var ally := Link.Couch.new()
var world := Session.new()
var checks := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL guest jitter ",label)

func poses() -> void:
	var board := Radar.new()
	board.size = Vector2(512,388)
	root.add_child(board)
	var cells := PackedByteArray()
	cells.resize(81)
	var data := {"cells":cells,"paused":false,"armed":true,"hp":70,"cooldown":0,
		"pilot":Vector2.ZERO,"spirit":Vector2.RIGHT,"threats":[Vector2.UP]}
	board.sync(data)
	expect(board._shown==data and not board.is_processing(),"first pose immediate")
	data.pilot.x = 0.2
	data.spirit.x = 1.4
	data.threats[0].y = -0.8
	data.hp = 55
	data.cooldown = 7
	var sent := var_to_bytes(data)
	board.sync(data)
	expect(board.packet==data and board._shown.spirit==Vector2.RIGHT,"independent display pose")
	expect(board._shown.hp==55 and board._shown.cooldown==7 and not board.relief.lantern._spark.visible,"immediate status and mend")
	board._process(Radar.BLEND_SECONDS*0.5)
	expect(board._shown.pilot.is_equal_approx(Vector2(0.1,0)) and board._shown.threats[0].is_equal_approx(Vector2(0,-0.9)),"midpoint of pilot and foe")
	expect(board.relief.lantern.position.is_equal_approx(Vector3(1.2,0,0)),"relief follows marks")
	expect(var_to_bytes(data)==sent and board.packet==data,"no authoritative pose edits")
	data.hp = 54
	board.sync(data)
	expect(is_equal_approx(board._age,Radar.BLEND_SECONDS*0.5),"health does not restart tween")
	data.spirit.x = 1.6
	board.sync(data)
	expect(board._shown.spirit.is_equal_approx(Vector2(1.2,0)),"early survey starts at displayed position")
	board._process(1.0)
	expect(board._shown==data and not board.is_processing(),"no extrapolation or idle redraws")
	data.spirit.x = 1.7
	data.cells[0] = 1
	board.sync(data)
	expect(board._shown==data,"terrain change snaps")
	data.spirit.x = -2.0
	board.sync(data)
	expect(board._shown==data,"recall snaps")
	data.pilot.x = -0.49
	board.sync(data)
	expect(board._shown==data,"origin shift snaps even on uniform ground")
	data.threats.clear()
	data.spirit.x = -2.1
	board.sync(data)
	expect(board._shown==data and board.relief.foes.visible_instance_count==0,"enemy removal immediate")
	data.spirit.x = -2.3
	board.sync(data)
	board.configure(true,false)
	expect(board._shown==data and not board.is_processing() and board.relief==null,"reduced mode cancels blend")
	data.spirit.x = -2.4
	board.sync(data)
	expect(board._shown==data,"reduced movement snaps")
	board.configure(false,false)
	data.spirit.x = -2.5
	board.sync(data)
	board.sync(data,true)
	expect(board._shown==data and not board.is_processing() and board.accessibility_description.contains("stalled"),"lost signal interrupts animation")
	data.spirit.x = -2.6
	board.sync(data)
	expect(board._shown==data,"first recovery pose snaps")
	board.free()

func frames(count: int, held: bool, paused := false) -> void:
	for i in count:
		guest.feed(Vector2.RIGHT if held else Vector2.ZERO,held,held)
		OS.delay_msec(17)
		guest.poll(null,null,false)
		host.poll(world.s,ally,paused)
		await process_frame

func interruption() -> void:
	world.begin(1,1927,1)
	host._loopback_port = 0
	if not host.host(world.s,ally,"127.0.0.1"):
		expect(false,"loopback host")
		return
	guest._loopback_port = host._server.get_local_port()
	expect(guest.join("127.0.0.1",host.code),"loopback join")
	await frames(15,false)
	expect(guest.linked and guest.radar.armed and not guest.release_required,"initial neutral handshake")
	var panel := PanelUI.new()
	root.add_child(panel)
	panel.present(guest)
	for i in 5: await process_frame
	await frames(6,true)
	panel.refresh()
	expect(ally._shot and ally._axis.x>0,"control before gap")
	var pad := panel.pad
	expect(pad._press(1,pad.cast_box.get_center()) and pad._press(2,pad.mend_box.get_center()),"touches pending")
	var survey := guest.radar.duplicate(true)
	host._next = Time.get_ticks_msec()+1000
	guest.poll(null,null,false)
	guest._last = Time.get_ticks_msec()-Link.IDLE_MS-1
	guest.feed(Vector2.LEFT,true,true)
	guest._next = 0
	guest.poll(null,null,false)
	panel.refresh()
	expect(guest.stalled and guest.linked and guest.release_required and guest.radar==survey,"soft stall keeps validated data")
	expect(panel.notice.text.contains("stalled") and pad.radar._stalled,"signal visible on pad")
	expect(not pad._active and pad._touches.is_empty() and pad.buttons()==0 and not pad._move(1,Vector2.ZERO),"touch capture dropped")
	expect(guest._command().decode_u32(12)==0,"queued input discarded")
	await frames(5,true)
	expect(ally._axis.is_zero_approx() and not ally._shot and not ally._mend,"neutral reaches host during one-way stall")
	host._next = 0
	await frames(8,true)
	panel.refresh()
	expect(not guest.stalled and guest.release_required and not pad._active and not ally._shot,"held controls stay locked on recovery")
	await frames(7,false)
	panel.refresh()
	expect(not guest.release_required and pad._active and not pad._move(1,Vector2.ONE),"fresh neutral required, old drag ignored")
	await frames(6,true)
	expect(ally._shot and ally._axis.x>0,"new control reaches host")
	await frames(8,true,true)
	await frames(9,true)
	expect(guest.release_required and not ally._shot and ally._axis.is_zero_approx(),"held keys cannot leak across pause")
	await frames(10,false)
	await frames(6,true)
	expect(ally._shot and ally._axis.x>0,"fresh control after host resumes")
	guest.feed(Vector2.RIGHT,true,true)
	panel.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	expect(guest.release_required and not pad._active and guest._command().decode_u32(12)==0,"window focus loss clears queued actions")
	await frames(5,false)
	expect(guest.release_required and not ally._shot,"background neutral does not unlock")
	panel.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	await frames(5,true)
	expect(guest.release_required and ally._axis.is_zero_approx(),"held on focus return")
	await frames(5,false)
	panel.refresh()
	expect(not guest.release_required and pad._active,"release after focus return")
	# A new survey is already queued when the guest resumes polling.
	host._next = 0
	host.poll(world.s,ally,false)
	OS.delay_msec(10)
	var before := guest._incoming
	guest.feed(Vector2.LEFT,true,true)
	guest._last = Time.get_ticks_msec()-Link.IDLE_MS-1
	guest.poll(null,null,false)
	panel.refresh()
	expect(guest._incoming>before and not guest.stalled and guest.release_required and not pad._active,"late packet in same poll cannot restore a hold")
	expect(guest._command().decode_u32(12)==0,"late burst cannot replay queued buttons")
	guest._last = Time.get_ticks_msec()-Link.LOST_MS-1
	guest.poll(null,null,false)
	panel.refresh()
	expect(not guest.active and not guest.stalled and not guest.release_required and guest.radar.is_empty() and not panel.guest_controls(),"hard timeout clears session")
	panel.close()
	panel.free()

func run() -> void:
	poses()
	await interruption()
	guest.stop()
	host.stop()
	await process_frame
	print("Lantern jitter ",checks," checks, ",failed," failures")
	quit(int(failed!=0))
