extends SceneTree
## Actual loopback UDP packets and monotonic-clock timeout coverage.
const Relay = preload("res://multiplayer/relay.gd")
const Protocol = preload("res://multiplayer/protocol.gd")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("RELAY EDGE FAIL " + label)
func send(sock: PacketPeerUDP, msg: Dictionary) -> void:
	check(sock.put_packet(Protocol.encode(msg)) == OK,"sent " + str(msg.t))
func tick(r, n: int = 1) -> void:
	for i: int in n:
		await create_timer(0.01).timeout
		r.poll(0.1)
# UDP delivery and event-loop scheduling are asynchronous. Keep polling until
# the specific sequence is accepted or the real-time deadline is reached.
# Repeated sequence packets model normal retransmission without accepting a
# stale earlier sequence or assuming a 10 ms scheduler guarantee.
func send_until_sequence(r, sock: PacketPeerUDP, msg: Dictionary, expected: int) -> bool:
	var deadline := Time.get_ticks_msec() + 2000
	while Time.get_ticks_msec() < deadline:
		r.poll(0.0)
		if sock.put_packet(Protocol.encode(msg)) != OK:
			return false
		for i: int in 4:
			r.poll(0.01)
			if r._last_seq == expected:
				return true
			await create_timer(0.01).timeout
	return false
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var port := randi_range(24000,59000)
	var host = Relay.new()
	var err: Error = host.host(port)
	if err != OK:
		push_error("Could not bind loopback host " + str(err))
		quit(1)
		return
	var attacker := PacketPeerUDP.new()
	check(attacker.bind(0,"127.0.0.1") == OK,"peer binds")
	check(attacker.set_dest_address("127.0.0.1",port) == OK,"peer destination")
	send(attacker,{"v":1,"t":"hello","nonce":1})
	await tick(host,3)
	check(host.connected,"host connected from hello")
	send(attacker,{"v":1,"t":"input","seq":7,"dx":1.0,"dy":0.0})
	await tick(host,1)
	check(host._last_seq == 7 and host.position.x > 0,"fresh input accepted")
	await create_timer(0.35).timeout
	for n: int in 5:
		send(attacker,{"v":1,"t":"ping","seq":n})
		await tick(host,1)
	var stopped: Vector2 = host.position
	check(host.connected and host._direction == Vector2.ZERO,"ping keeps session alive but not stale movement")
	for n: int in 5:
		send(attacker,{"v":1,"t":"ping","seq":n+20})
		await tick(host,1)
	check(host.position == stopped,"stale movement remains stopped")
	var rejected: int = host.rejected
	send(attacker,{"v":1,"t":"input","seq":7,"dx":-1.0,"dy":0.0})
	await tick(host,1)
	check(host.rejected > rejected and host._last_seq == 7 and host._direction == Vector2.ZERO,"duplicate input cannot reset freshness")
	send(attacker,{"v":1,"t":"input","seq":6,"dx":-1.0,"dy":0.0})
	await tick(host,1)
	check(host._last_seq == 7 and host._direction == Vector2.ZERO,"stale input rejected")
	var age_before: int = host._last_active_ms
	send(attacker,{"v":1,"t":"hello","nonce":1})
	await tick(host,1)
	check(host._last_seq == 7 and host._last_active_ms == age_before,"duplicate hello cannot reset sequence or liveness")
	# Data queued before a stopped poll loop must not move the player on resume.
	var before_pause: Vector2 = host.position
	send(attacker,{"v":1,"t":"input","seq":8,"dx":1.0,"dy":0.0})
	await create_timer(0.35).timeout
	await tick(host,1)
	check(host.connected and host.position == before_pause and host._last_seq == 7,"queued input after short pause rejected")
	var fresh_after_pause: bool = await send_until_sequence(host,attacker,{"v":1,"t":"input","seq":9,"dx":1.0,"dy":0.0},9)
	check(fresh_after_pause and host.position.x > before_pause.x,"new input after resume accepted")
	# A long pause expires the session before draining the buffered packet.
	var before_timeout: Vector2 = host.position
	send(attacker,{"v":1,"t":"input","seq":10,"dx":1.0,"dy":0.0})
	await create_timer(3.15).timeout
	await tick(host,1)
	check(not host.connected and host.position == before_timeout,"old input after peer timeout rejected")
	send(attacker,{"v":1,"t":"hello","nonce":2})
	await tick(host,1)
	check(host.connected and host._last_seq == -1,"rehello creates fresh session")
	send(attacker,{"v":1,"t":"input","seq":1,"dx":-1.0,"dy":0.0})
	await tick(host,1)
	check(host._last_seq == 1 and host.position.x < before_timeout.x,"fresh input after rehello works")
	# More than the 64-packet per-poll budget must all remain stale.
	var before_backlog: Vector2 = host.position
	for seq: int in range(2,82):
		send(attacker,{"v":1,"t":"input","seq":seq,"dx":1.0,"dy":0.0})
	await create_timer(0.35).timeout
	await tick(host,2)
	check(host.position == before_backlog and host._last_seq == 1,"all 80 queued stale packets ignored across polls")
	send(attacker,{"v":1,"t":"input","seq":82,"dx":1.0,"dy":0.0})
	await tick(host,1)
	check(host._last_seq == 82 and host.position.x > before_backlog.x,"fresh packet accepted after stale backlog drained")
	host.close()
	attacker.close()
	# Restart a host at the same address. The client must discard the prior
	# session's state sequence when a fresh welcome arrives after timeout.
	var server := PacketPeerUDP.new()
	check(server.bind(port,"127.0.0.1") == OK,"mock host binds")
	var client = Relay.new()
	check(client.join(port) == OK,"client initiates")
	await create_timer(0.03).timeout
	check(server.get_available_packet_count() > 0,"hello delivered")
	if server.get_available_packet_count() > 0:
		server.get_packet()
		check(server.set_dest_address(server.get_packet_ip(),server.get_packet_port()) == OK,"host reply destination")
	send(server,{"v":1,"t":"welcome","id":2,"x":0.0,"y":0.0})
	await tick(client,1)
	check(client.connected,"client welcomed")
	var first_state: bool = await send_until_sequence(client,server,{"v":1,"t":"state","seq":100,"x":3.0,"y":0.0},100)
	check(first_state and client.position.x == 3.0,"old host state accepted")
	await create_timer(3.15).timeout
	await tick(client,1)
	check(not client.connected,"client timed out")
	send(server,{"v":1,"t":"welcome","id":2,"x":1.0,"y":0.0})
	await tick(client,1)
	send(server,{"v":1,"t":"state","seq":1,"x":2.0,"y":0.0})
	await tick(client,1)
	check(client.connected and client._last_seq == 1 and client.position.x == 2.0,"new host sequence accepted after reconnect")
	client.close()
	server.close()
	print("LAN relay edge checks %d, failures %d" % [checks, failures])
	quit(0 if failures == 0 else 1)
