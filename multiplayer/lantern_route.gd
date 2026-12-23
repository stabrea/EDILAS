extends RefCounted
## Optional, ephemeral two-player rendezvous. Neither a URL nor an invitation
## is loaded from a record. Only the loopback fixture accepts cleartext.
const CONNECT_LIMIT := 12000
const LOBBY_LIMIT := 120000
const MAX_BUFFER := 16384
const MAX_QUEUE := 16
const PATH := "/lantern"
enum Phase { CLOSED, CONNECTING, REQUESTED, WAITING, PAIRED }

var phase := Phase.CLOSED
var ticket := ""
var reason := ""
var _socket: WebSocketPeer
var _created := 0
var _offer := false
var _request := PackedByteArray()

static func valid_domain(domain: String) -> bool:
	if domain.length()<4 or domain.length()>253 or domain.to_lower()!=domain:return false
	var parts:=domain.split(".")
	if parts.size()<2 or parts[-1].length()<2 or parts[-1].is_valid_int():return false
	for label in parts:
		if label.is_empty() or label.length()>63 or label.begins_with("-") or label.ends_with("-"):return false
		for ch in label:
			if not ch in "abcdefghijklmnopqrstuvwxyz0123456789-":return false
	return true

static func valid_ticket(value: String) -> bool:
	if value.length()!=32:return false
	for c in value:
		if not c in "0123456789abcdef":return false
	return true

func begin(server: String, offer: bool, invite: String, local_port: int=0) -> bool:
	if phase!=Phase.CLOSED:return false
	if (offer and invite!="") or (not offer and not valid_ticket(invite)):
		reason="Enter the full invitation."
		return false
	var url: String
	if local_port>0 and local_port<=65535 and server=="127.0.0.1":
		url="ws://127.0.0.1:%d%s"%[local_port,PATH]
	elif local_port==0 and valid_domain(server):
		url="wss://"+server+PATH
	else:
		reason="Enter a relay domain without a path or port."
		return false
	_request=PackedByteArray([1 if offer else 2])
	if not offer:_request.append_array(invite.hex_decode())
	_offer=offer
	_created=Time.get_ticks_msec()
	_socket=WebSocketPeer.new()
	_socket.inbound_buffer_size=MAX_BUFFER
	_socket.outbound_buffer_size=MAX_BUFFER
	_socket.max_queued_packets=MAX_QUEUE
	if _socket.connect_to_url(url)!=OK:
		close("Could not start the relay connection.")
		return false
	phase=Phase.CONNECTING
	reason=""
	return true

func close(why: String="") -> void:
	if _socket:
		_socket.close()
	_socket=null
	ticket=""
	_request.clear()
	phase=Phase.CLOSED
	reason=why

func advance(now: int) -> void:
	if not _socket:return
	if phase in [Phase.CONNECTING,Phase.REQUESTED] and now-_created>CONNECT_LIMIT:
		close("Relay did not answer. Check the server and connection.")
		return
	if phase==Phase.WAITING and now-_created>LOBBY_LIMIT:
		close("Invite expired. Make a fresh invitation.")
		return
	_socket.poll()
	match _socket.get_ready_state():
		WebSocketPeer.STATE_CONNECTING: return
		WebSocketPeer.STATE_CLOSING,WebSocketPeer.STATE_CLOSED:
			close("Connection ended. Check the relay and request a fresh invite.")
			return
	if phase==Phase.CONNECTING:
		if _socket.put_packet(_request)!=OK:
			close("Cannot send the invitation request.")
			return
		_request.clear()
		phase=Phase.REQUESTED
	while phase!=Phase.PAIRED and _socket.get_available_packet_count()>0:
		var payload:=_socket.get_packet()
		if _socket.was_string_packet() or _socket.get_packet_error()!=OK:
			close("Unexpected reply from relay.")
			return
		if phase==Phase.REQUESTED and _offer and payload.size()==17 and payload[0]==3:
			ticket=payload.slice(1).hex_encode()
			phase=Phase.WAITING
		elif payload==PackedByteArray([4]) and (phase==Phase.WAITING if _offer else phase==Phase.REQUESTED):
			phase=Phase.PAIRED
			ticket=""
		else:
			close("Cannot pair. Check your server and invitation.")
			return

func pending() -> int:
	return _socket.get_available_packet_count() if phase==Phase.PAIRED else 0

func read() -> PackedByteArray:
	if pending()<=0:return PackedByteArray()
	var packet:=_socket.get_packet()
	if _socket.was_string_packet() or _socket.get_packet_error()!=OK:return PackedByteArray()
	return packet

func write(packet: PackedByteArray) -> bool:
	return phase==Phase.PAIRED and _socket.get_current_outbound_buffered_amount()<4096 and _socket.put_packet(packet)==OK
