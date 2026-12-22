extends RefCounted
## Experimental host-authoritative world-motion transport. No gameplay or saves.
const Session = preload("res://core/session.gd")
const Body = preload("res://combat/space.gd")
const Protocol = preload("res://multiplayer/world_protocol.gd")
const TIMEOUT := 3.0
const INPUT_TIMEOUT := 0.25
const SPEED := 3.0
const RATE := 0.05
var socket := PacketPeerUDP.new()
var connected := false
var position := Vector2.ZERO
var host_position := Vector2.ZERO
var seed_value := 1927
var session = Session.new()
var host_direction := Vector2.ZERO

func configure(seed: int) -> void:
	seed_value = seed
	session.begin(1,seed,1)
	session.s.unlocked = 6
	position = session.world.spawn()
	host_position = session.world.spawn()

func move_host(direction: Vector2) -> void:
	if is_finite(direction.x) and is_finite(direction.y):
		host_direction = direction.limit_length(1.0)
var sent := 0
var received := 0
var rejected := 0
var rtt_ms := -1.0
var peer_count := 0
var _host := false
var _peer_ip := ""
var _peer_port := 0
var _expected_ip := "127.0.0.1"
var _last_active_ms := 0
var _last_input_ms := 0
var _last_poll_ms := 0
var _discard_remaining := 0
var _send_age := 0.0
var _seq := 0
var _last_seq := -1
var _state_seq := 0
var _direction := Vector2.ZERO
var _last_ping := 0
var _ping_at := 0

func host(port: int, bind_address: String = "127.0.0.1") -> Error:
	if port < 1 or port > 65535 or not bind_address.is_valid_ip_address() or ":" in bind_address: return ERR_INVALID_PARAMETER
	_host = true
	return socket.bind(port,bind_address)

func join(port: int, host_address: String = "127.0.0.1") -> Error:
	if port < 1 or port > 65535 or not host_address.is_valid_ip_address() or ":" in host_address or host_address == "0.0.0.0": return ERR_INVALID_PARAMETER
	_host = false
	_peer_port = port
	_expected_ip = host_address
	var err := socket.bind(0,"127.0.0.1" if host_address == "127.0.0.1" else "0.0.0.0")
	if err != OK: return err
	err = socket.set_dest_address(host_address,port)
	if err != OK: return err
	_send({"v":2,"t":"hello","nonce":1})
	return OK

func _send(msg: Dictionary) -> void:
	var data: PackedByteArray = Protocol.encode(msg)
	if not data.is_empty() and socket.put_packet(data) == OK:
		sent += 1

func move(direction: Vector2) -> void:
	if not is_finite(direction.x) or not is_finite(direction.y): return
	_direction = direction.limit_length(1.0)

func ping() -> void:
	_last_ping = (_last_ping + 1) % 2147483647
	_ping_at = Time.get_ticks_msec()
	_send({"v":2,"t":"ping","seq":_last_ping})

func poll(delta: float) -> void:
	var dt := clampf(delta,0.0,0.1)
	var now := Time.get_ticks_msec()
	var delayed := _last_poll_ms > 0 and now - _last_poll_ms >= int(INPUT_TIMEOUT * 1000)
	_last_poll_ms = now
	if delayed and _host:
		_direction = Vector2.ZERO
		_last_input_ms = 0
		_discard_remaining = socket.get_available_packet_count()
	if connected and now - _last_active_ms > int(TIMEOUT * 1000):
		connected = false
		peer_count = 0
		_direction = Vector2.ZERO
		_peer_ip = ""
		if _host: _peer_port = 0
	_send_age += dt
	for i: int in mini(socket.get_available_packet_count(),64):
		var buffered := _discard_remaining > 0
		if buffered: _discard_remaining -= 1
		var packet := socket.get_packet()
		var ip := socket.get_packet_ip()
		var port := socket.get_packet_port()
		var m: Dictionary = Protocol.decode(packet)
		if m.is_empty():
			rejected += 1
			continue
		if _host and m.t == "hello":
			if connected and (ip != _peer_ip or port != _peer_port):
				rejected += 1
				continue
			if not connected:
				_last_active_ms = Time.get_ticks_msec()
				_state_seq = 0
				_last_seq = -1
				_direction = Vector2.ZERO
				_last_input_ms = 0
			_peer_ip = ip
			_peer_port = port
			socket.set_dest_address(ip,port)
			connected = true
			peer_count = 1
			_send({"v":2,"t":"welcome","id":2,"x":position.x,"y":position.y,"hx":host_position.x,"hy":host_position.y,"seed":seed_value})
			continue
		if _host and (not connected or ip != _peer_ip or port != _peer_port):
			rejected += 1
			continue
		if not _host and (ip != _expected_ip or port != _peer_port):
			rejected += 1
			continue
		var accepted := false
		match m.t:
			"welcome":
				if not _host and not connected:
					accepted = true
					_last_seq = -1
					connected = true
					peer_count = 1
					configure(int(m.seed))
					position = Vector2(m.x,m.y)
					host_position = Vector2(m.hx,m.hy)
			"input":
				if _host and not buffered and int(m.seq) > _last_seq:
					accepted = true
					_last_seq = int(m.seq)
					_direction = Vector2(m.dx,m.dy)
					_last_input_ms = Time.get_ticks_msec()
			"state":
				if not _host and connected and int(m.seq) > _last_seq:
					accepted = true
					_last_seq = int(m.seq)
					position = Vector2(m.x,m.y)
					host_position = Vector2(m.hx,m.hy)
			"ping":
				accepted = connected
				if not accepted: continue
				_send({"v":2,"t":"pong","seq":int(m.seq)})
			"pong":
				if connected and int(m.seq) == _last_ping and _ping_at > 0:
					accepted = true
					rtt_ms = float(Time.get_ticks_msec()-_ping_at)
					_ping_at = 0
		if accepted:
			received += 1
			_last_active_ms = Time.get_ticks_msec()
		else:
			rejected += 1
	if connected and Time.get_ticks_msec() - _last_active_ms > int(TIMEOUT * 1000):
		connected = false
		peer_count = 0
		_direction = Vector2.ZERO
		_peer_ip = ""
		if _host: _peer_port = 0
	if _host and connected:
		if _last_input_ms == 0 or Time.get_ticks_msec() - _last_input_ms >= int(INPUT_TIMEOUT * 1000): _direction = Vector2.ZERO
		if session.s == null: return
		host_position = Body.move_safe(session.s,host_position,host_direction * SPEED * dt)
		position = Body.move_safe(session.s,position,_direction * SPEED * dt)
	if _send_age >= RATE:
		_send_age = 0
		if _host and connected:
			_state_seq = (_state_seq + 1) % 2147483647
			_send({"v":2,"t":"state","seq":_state_seq,"x":position.x,"y":position.y,"hx":host_position.x,"hy":host_position.y})
		elif not _host:
			if connected:
				_seq = (_seq + 1) % 2147483647
				_send({"v":2,"t":"input","seq":_seq,"dx":_direction.x,"dy":_direction.y})
			else:
				_send({"v":2,"t":"hello","nonce":1})

func close() -> void:
	socket.close()
	connected = false
	peer_count = 0
	_direction = Vector2.ZERO
	_last_active_ms = 0
	_last_input_ms = 0
	_last_poll_ms = 0
	_discard_remaining = 0
	_last_seq = -1
	_seq = 0
	_state_seq = 0
	_ping_at = 0
