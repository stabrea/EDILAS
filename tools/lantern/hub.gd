extends RefCounted
## Two participants per room. The relay only understands the invitation and
## packet boundaries. The host remains authoritative for all gameplay.
const LOCAL := "127.0.0.1"
const MAX_CONNECTIONS := 32
const MAX_PENDING := 12
const MAX_ACCEPTS := 4
const REQUEST_MS := 5000
const INVITE_MS := 120000
const LOST_MS := 4000
const BURST := 16
const RATE_PER_SECOND := 45
const MAX_BUFFER := 8192
const HOST_BYTES := 152
const GUEST_BYTES := 16
const INVITE_BYTES := 16

class Peer:
	var id: int
	var tcp: StreamPeerTCP
	var ws := WebSocketPeer.new()
	var host := false
	var partner := 0
	var deadline: int
	var invite := ""
	var allowance := float(BURST)
	var last_tick: int

var port := 0
var _listener := TCPServer.new()
var _random := Crypto.new()
var _peers: Dictionary[int, Peer] = {}
var _offers: Dictionary[String, int] = {}
var _next_id := 1
var _accept_budget := float(MAX_CONNECTIONS)
var _accept_tick := 0

func start(requested_port: int = 0) -> bool:
	if _listener.is_listening() or requested_port < 0 or requested_port > 65535:
		return false
	if _listener.listen(requested_port, LOCAL) != OK:
		return false
	port = _listener.get_local_port()
	_accept_budget = float(MAX_CONNECTIONS)
	_accept_tick = Time.get_ticks_msec()
	return true

func stop() -> void:
	if _listener.is_listening():
		_listener.stop()
	for id: int in _peers.keys():
		_drop(id)
	_offers.clear()
	port = 0

func _close(peer: Peer) -> void:
	_peers.erase(peer.id)
	if not peer.invite.is_empty():
		_offers.erase(peer.invite)
		peer.invite = ""
	if peer.ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		peer.ws.close()
		peer.ws.poll()
	peer.tcp.disconnect_from_host()

func _drop(id: int) -> void:
	var peer: Peer = _peers.get(id)
	if not peer:
		return
	var other: Peer = _peers.get(peer.partner)
	_close(peer)
	if other:
		_close(other)

func _accept(now: int) -> void:
	# All clients arrive through the same loopback endpoint. Limit the
	# broker globally instead of assuming each TCP address is distinct.
	_accept_budget = minf(MAX_CONNECTIONS, _accept_budget + (now - _accept_tick) * 0.012)
	_accept_tick = now
	for i in MAX_ACCEPTS:
		if _accept_budget < 1.0 or not _listener.is_connection_available():
			return
		_accept_budget -= 1.0
		var tcp := _listener.take_connection()
		if not tcp:
			continue
		if _peers.size() >= MAX_CONNECTIONS or tcp.get_connected_host() != LOCAL:
			tcp.disconnect_from_host()
			continue
		var peer := Peer.new()
		peer.tcp = tcp
		peer.ws.inbound_buffer_size = MAX_BUFFER
		peer.ws.outbound_buffer_size = MAX_BUFFER
		peer.ws.max_queued_packets = BURST + 1
		peer.tcp.set_no_delay(true)
		if peer.ws.accept_stream(tcp) != OK:
			tcp.disconnect_from_host()
			continue
		peer.id = _next_id
		_next_id += 1
		peer.deadline = now + REQUEST_MS
		peer.last_tick = now
		_peers[peer.id] = peer

func _send(peer: Peer, data: PackedByteArray) -> bool:
	if peer.ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return false
	if peer.ws.get_current_outbound_buffered_amount() + data.size() > MAX_BUFFER / 2:
		return false
	return peer.ws.send(data, WebSocketPeer.WRITE_MODE_BINARY) == OK

func _open(peer: Peer, now: int) -> bool:
	if _offers.size() >= MAX_PENDING:
		return false
	var invite := _random.generate_random_bytes(INVITE_BYTES)
	if invite.size() != INVITE_BYTES or _offers.has(invite.hex_encode()):
		return false
	peer.host = true
	peer.invite = invite.hex_encode()
	peer.deadline = now + INVITE_MS
	_offers[peer.invite] = peer.id
	var reply := PackedByteArray([3])
	reply.append_array(invite)
	return _send(peer, reply)

func _join(peer: Peer, data: PackedByteArray, now: int) -> bool:
	var key := data.slice(1).hex_encode()
	var owner: Peer = _peers.get(_offers.get(key, 0))
	if not owner or owner.deadline <= now or owner.partner != 0:
		return false
	# Remove the invitation before any matching traffic can be forwarded.
	_offers.erase(key)
	owner.invite = ""
	owner.partner = peer.id
	peer.partner = owner.id
	owner.deadline = now + LOST_MS
	peer.deadline = owner.deadline
	var paired := PackedByteArray([4])
	return _send(owner, paired) and _send(peer, paired)

func _packet(peer: Peer, data: PackedByteArray, now: int) -> bool:
	if peer.partner == 0:
		# A waiting host cannot claim a second room or preload actions.
		if peer.host or peer.ws.get_available_packet_count() > 0:
			return false
		if data.size() == 1 and data[0] == 1:
			return _open(peer, now)
		if data.size() == INVITE_BYTES + 1 and data[0] == 2:
			return _join(peer, data, now)
		return false
	if data.size() != (HOST_BYTES if peer.host else GUEST_BYTES):
		return false
	var other: Peer = _peers.get(peer.partner)
	if not other or other.deadline <= now:
		return false
	peer.deadline = now + LOST_MS
	return _send(other, data)

func poll() -> void:
	if not _listener.is_listening():
		return
	var now := Time.get_ticks_msec()
	_accept(now)
	var ids := _peers.keys()
	# Expiry and closure always win over a queued invitation or input.
	for id: int in ids:
		var peer: Peer = _peers.get(id)
		if not peer:
			continue
		peer.ws.poll()
		if now >= peer.deadline or peer.ws.get_ready_state() >= WebSocketPeer.STATE_CLOSING:
			_drop(id)
	for id: int in ids:
		var peer: Peer = _peers.get(id)
		if not peer or peer.ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
			continue
		peer.allowance = minf(BURST, peer.allowance + (now-peer.last_tick)*RATE_PER_SECOND/1000.0)
		peer.last_tick = now
		var queued := peer.ws.get_available_packet_count()
		if queued > peer.allowance:
			_drop(id)
			continue
		for i in queued:
			peer.allowance -= 1.0
			var data := peer.ws.get_packet()
			if peer.ws.get_packet_error() != OK or peer.ws.was_string_packet() or not _packet(peer, data, now):
				_drop(id)
				break
