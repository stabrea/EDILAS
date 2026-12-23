extends SceneTree
## The two game roles run on real loopback WebSocket streams. No campaign
## objects, persistent storage, external addresses or credentials are used.
const Hub = preload("res://tools/lantern/hub.gd")
const Runner = preload("res://tools/lantern/run.gd")
var hub := Hub.new()
var clients: Array[WebSocketPeer] = []
var checks := 0
var failures := 0

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL hub ",message)

func _initialize() -> void:
	run.call_deferred()

func pump(ticks: int = 8) -> void:
	for i in ticks:
		for client: WebSocketPeer in clients:
			if client.get_ready_state() != WebSocketPeer.STATE_CLOSED:
				client.poll()
		hub.poll()
		OS.delay_msec(2)

func connect_peer() -> WebSocketPeer:
	var peer := WebSocketPeer.new()
	clients.append(peer)
	var url := "ws://127.0.0.1:%d/lantern" % hub.port
	expect(peer.connect_to_url(url)==OK,"connect locally")
	for i in 80:
		pump(1)
		if peer.get_ready_state()!=WebSocketPeer.STATE_CONNECTING:
			break
	expect(peer.get_ready_state()==WebSocketPeer.STATE_OPEN,"upgrade complete")
	if peer.get_ready_state()==WebSocketPeer.STATE_OPEN:
		peer.set_no_delay(true)
	return peer

func packet(size: int, seed_value: int = 1) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(size)
	for i in size:
		data[i]=(seed_value+i)%256
	return data

func received(peer: WebSocketPeer) -> PackedByteArray:
	for i in 60:
		pump(1)
		if peer.get_available_packet_count()>0:
			var bytes := peer.get_packet()
			expect(not peer.was_string_packet(),"binary response")
			return bytes
		if peer.get_ready_state()==WebSocketPeer.STATE_CLOSED:
			break
	expect(false,"expected reply")
	return PackedByteArray()

func offer(owner: WebSocketPeer) -> PackedByteArray:
	expect(owner.put_packet(PackedByteArray([1]))==OK,"room request")
	var reply := received(owner)
	expect(reply.size()==17 and reply[0]==3,"fresh invitation")
	if reply.size()!=17:
		return PackedByteArray()
	reply[0]=2
	return reply

func paired(owner: WebSocketPeer, guest: WebSocketPeer, code: PackedByteArray) -> void:
	expect(guest.put_packet(code)==OK,"send join")
	for client: WebSocketPeer in [owner,guest]:
		expect(received(client)==PackedByteArray([4]),"pair confirmed before play")
	expect(hub._offers.is_empty(),"invite consumed")

func closed(peer: WebSocketPeer) -> bool:
	for i in 60:
		pump(1)
		if peer.get_ready_state()==WebSocketPeer.STATE_CLOSED:
			return true
	return false

func run() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	expect(Runner != null and hub.port==0 and hub._peers.is_empty(),"off by default")
	expect(not hub.start(-1) and not hub.start(65536),"invalid ports")
	expect(hub.start() and hub.port>0 and not hub.start(),"single ephemeral listener")
	var owner:=connect_peer()
	if owner.get_ready_state()!=WebSocketPeer.STATE_OPEN:
		hub.stop()
		quit(1)
		return
	var token:=offer(owner)
	if token.size()!=17:
		hub.stop()
		quit(1)
		return
	for data: PackedByteArray in [packet(16),packet(152),packet(1,2),packet(17,2),packet(18,2),packet(17,1)]:
		var stranger:=connect_peer()
		stranger.put_packet(data)
		expect(closed(stranger),"invalid join rejected")
		expect(hub._offers.size()==1 and owner.get_ready_state()==WebSocketPeer.STATE_OPEN,"invalid join cannot close room")
	var text:=connect_peer()
	text.send_text("1")
	expect(closed(text),"reject text command")
	var guest:=connect_peer()
	paired(owner,guest,token)
	var replay:=connect_peer()
	replay.put_packet(token)
	expect(closed(replay) and hub._peers.size()==2,"single use")
	for i in 8:
		owner.put_packet(packet(152,128+i))
		guest.put_packet(packet(16,80+i))
	for i in 8:
		expect(received(guest)==packet(152,128+i),"survey unchanged and ordered")
		expect(received(owner)==packet(16,80+i),"command unchanged and ordered")
	guest.put_packet(packet(152))
	expect(closed(guest) and closed(owner) and hub._peers.is_empty(),"wrong command size drops both")

	owner=connect_peer()
	var fresh:=offer(owner)
	expect(fresh!=token,"new invitation differs")
	guest=connect_peer()
	paired(owner,guest,fresh)
	owner.put_packet(packet(16))
	expect(closed(guest) and closed(owner),"wrong survey size drops both")

	owner=connect_peer()
	token=offer(owner)
	var pending: Hub.Peer = hub._peers.values()[0]
	expect(pending.deadline-Time.get_ticks_msec()<=120000 and pending.deadline-Time.get_ticks_msec()>116000,"two-minute offer")
	pending.deadline=Time.get_ticks_msec()-1
	expect(closed(owner) and hub._offers.is_empty(),"expiry purges code")
	guest=connect_peer()
	guest.put_packet(token)
	expect(closed(guest),"expired invitation unusable")

	owner=connect_peer()
	token=offer(owner)
	owner.close()
	expect(closed(owner) and hub._offers.is_empty(),"cancelled room removed")
	owner=connect_peer()
	token=offer(owner)
	guest=connect_peer()
	paired(owner,guest,token)
	guest.close()
	expect(closed(owner) and closed(guest) and hub._peers.is_empty(),"guest disconnect closes pair")

	owner=connect_peer()
	token=offer(owner)
	guest=connect_peer()
	paired(owner,guest,token)
	for peer: Hub.Peer in hub._peers.values():
		peer.deadline = Time.get_ticks_msec()-1
	expect(closed(owner) and closed(guest) and hub._peers.is_empty(),"idle peer disconnects pair")
	owner=connect_peer()
	token=offer(owner)
	guest=connect_peer()
	paired(owner,guest,token)
	for i in Hub.BURST+1:
		guest.put_packet(packet(16,i))
	expect(closed(owner) and closed(guest) and hub._peers.is_empty(),"burst limited")
	owner=connect_peer()
	token=offer(owner)
	hub.stop()
	hub.stop()
	expect(closed(owner) and hub.port==0 and hub._peers.is_empty() and hub._offers.is_empty(),"shutdown drops pending")
	expect(hub.start(0),"restart listener")
	var offers: Array[WebSocketPeer] = []
	for i in Hub.MAX_PENDING:
		var waiting:=connect_peer()
		offer(waiting)
		offers.append(waiting)
	var overflow:=connect_peer()
	overflow.put_packet(PackedByteArray([1]))
	expect(closed(overflow) and hub._offers.size()==Hub.MAX_PENDING,"room limit holds")
	var paused_offer:=offers[0]
	paused_offer.put_packet(PackedByteArray([1]))
	expect(closed(paused_offer) and hub._offers.size()==Hub.MAX_PENDING-1,"one invitation per waiting host")
	hub.stop()
	pump()
	expect(hub._peers.is_empty() and hub._offers.is_empty(),"callback cleanup")
	expect(hub.start(),"new listener for pending and shutdown test")
	var silent:=connect_peer()
	var joining: Hub.Peer = hub._peers.values()[0]
	joining.deadline=Time.get_ticks_msec()-1
	expect(closed(silent) and hub._peers.is_empty(),"first message expiry")
	owner=connect_peer()
	token=offer(owner)
	guest=connect_peer()
	paired(owner,guest,token)
	hub.stop()
	expect(closed(owner) and closed(guest) and hub._peers.is_empty(),"shutdown drops linked peers")
	print("Lantern hub ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
