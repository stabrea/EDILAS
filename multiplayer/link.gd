extends RefCounted
## One opt-in LAN controller per host. Never expose this plain TCP link to
## untrusted networks. Guests send only a steering vector and two buttons after joining.
const State = preload("res://core/state.gd")
const Couch = preload("res://multiplayer/couch.gd")
const Result = preload("res://multiplayer/lantern_result.gd")
const Route = preload("res://multiplayer/lantern_route.gd")
var route: Route
const PORT := 49736
const COMMAND := 16
const SURVEY := 152
# Bytes 147–151 follow the eight enemy slots. Older guests ignore the tail.
# Advertise only local facts about already visible actors, never a world ID.
const CUE := 147
const CUE_TAG := 0xc1
enum Aid { READY, FULL, FAR, COVER, CHARGING }
const ATTACKS := ["", "Strike", "Charge", "Slam"]
const MAGIC := 0x45444c31
const GOODBYE := 0x45444c58
const LOBBY_MS := 120000
const LOST_MS := 3500
const IDLE_MS := 250
# A loopback fixture may request an OS-assigned port. LAN always uses PORT.
var _loopback_port := PORT
var active := false
var hosting := false
var linked := false
var address := ""
var code := ""
var status := ""
var radar := {}
# Local guest state only. Keep the last validated survey intact during a gap.
var stalled := false
var release_required := false
var _neutral := false
var _guest_focused := true
var _socket: StreamPeerTCP
var _server: TCPServer
var _ally: Couch
var _owner := 0
var _start := 0
var _last := 0
var _sent := -1
var _serial := 0
var _incoming := 0
var _budget_at := 0
var _budget := 16.0
var _refused := 0
var _next := 0
var _welcomed := false
var _move := Vector2.ZERO
var _attack := false
var _mend := false
var _input_at := -1
var _armed := false
var _suspended := true
var _stamp := ""
var _tiles := PackedByteArray()

func _notification(what: int) -> void:
	if what==NOTIFICATION_PREDELETE and active: stop()

static func private_ip(value: String) -> bool:
	if value=="127.0.0.1": return true
	if value.length()>15 or value.length()<7: return false
	var parts := value.split(".")
	if parts.size()!=4: return false
	for part in parts:
		if not part.is_valid_int() or str(int(part))!=part or int(part)<0 or int(part)>255: return false
	if int(parts[3]) in [0,255]: return false
	var second := int(parts[1])
	return parts[0]=="10" or (parts[0]=="192" and second==168) or (parts[0]=="172" and second>=16 and second<=31)

static func addresses() -> Array[String]:
	var result: Array[String] = []
	for ip in IP.get_local_addresses():
		if ip!="127.0.0.1" and private_ip(ip) and not result.has(ip): result.append(ip)
	return result

func host(s: State, couch: Couch, ip: String) -> bool:
	if active:
		return false
	if not s or s.mode=="arena" or not couch or couch.enabled:
		status = "Leave local co-op and duels before hosting."
		return false
	if not private_ip(ip) or (ip!="127.0.0.1" and not addresses().has(ip)):
		status = "Choose this computer’s private IPv4 address."
		return false
	_server = TCPServer.new()
	if _server.listen(_loopback_port if ip=="127.0.0.1" else PORT,ip)!=OK:
		_server = null
		status = "Cannot host on this address. Check port 49736."
		return false
	_owner = s.get_instance_id()
	_ally = couch
	address = ip
	hosting = true
	active = true
	code = str(100000+Crypto.new().generate_random_bytes(4).decode_u32(0)%900000)
	_start = Time.get_ticks_msec()
	status = "Waiting for one friend. Invite expires in two minutes."
	return true

func join(ip: String, invite: String) -> bool:
	if active: return false
	if not private_ip(ip) or invite.length()!=6 or not invite.is_valid_int() or int(invite)<100000 or str(int(invite))!=invite:
		status = "Enter a private IPv4 address and six digits."
		return false
	var connection := StreamPeerTCP.new()
	if connection.connect_to_host(ip,_loopback_port if ip=="127.0.0.1" else PORT)!=OK:
		status = "Could not reach the host."
		return false
	_socket = connection
	address = ip
	code = invite
	active = true
	_start = Time.get_ticks_msec()
	_last = _start
	status = "Connecting…"
	return true

func via_relay(s: State, couch: Couch, server: String, offer: bool, invite: String="", local_port: int=0) -> bool:
	if active:return false
	# Joining from Records needs no campaign. A host must own a living pilgrim.
	if (offer and not s) or not couch or couch.enabled or (s and (s.mode=="arena" or s.hp<=0)):
		status="Finish combat and leave local co-op before connecting."
		return false
	var pipe:=Route.new()
	if not pipe.begin(server,offer,invite,local_port):
		status=pipe.reason
		return false
	route=pipe
	hosting=offer
	address=server
	active=true
	_owner=s.get_instance_id() if s else 0
	_ally=couch
	_start=Time.get_ticks_msec()
	_last=_start
	status="Connecting to relay…"
	return true

func invitation_seconds() -> int:
	if not active or not hosting or linked or code=="":return 0
	var elapsed := Time.get_ticks_msec() - (route._created if route else _start)
	return clampi(ceili(((Route.LOBBY_LIMIT if route else LOBBY_MS)-elapsed)/1000.0),0,120)

func _through_relay(s: State, couch: Couch, now: int) -> void:
	var current := s.get_instance_id() if s else 0
	if _owner!=current or couch!=_ally or (not hosting and couch.enabled):
		stop("Record changed. Relay closed.")
		return
	route.advance(now)
	if route.phase==Route.Phase.CLOSED:
		stop(route.reason)
		return
	if route.phase==Route.Phase.WAITING:
		code=route.ticket
		status="Share the invitation privately. It expires in two minutes."
	if route.phase!=Route.Phase.PAIRED:return
	if not _welcomed:
		_welcomed=true
		_last=now
		code=""
		if hosting:
			if not _ally.invite(s):
				stop("Lantern unavailable. Make a fresh invitation.")
				return
			linked=true
			status="Lantern connected."
	if now-_last>LOST_MS:
		stop("Relay connection lost.")
		return
	_budget=minf(16.0,_budget+maxi(0,now-_budget_at)*0.045)
	_budget_at=now
	while route.pending()>0:
		if _budget<1.0 or not _receive(route.read(),s):
			stop("Invalid lantern data. Connection closed.")
			return
		_budget-=1.0
		_last=now
	if now<_next or not linked or _wait_for_release(now):return
	_next=now+(80 if hosting else 45)
	if now-_input_at>IDLE_MS:
		_move=Vector2.ZERO
		_attack=false
		_mend=false
	_serial+=1
	if not route.write(_survey(s) if hosting else _command()):
		stop("Relay is falling behind. Link closed safely.")
		return
	_sent=now

func _lock_controls() -> void:
	release_required = true
	_neutral = false
	_move = Vector2.ZERO
	_attack = false
	_mend = false
	_input_at = -1

func guest_focus(focused: bool) -> void:
	if hosting or not active: return
	_guest_focused = focused
	if not linked: return
	if not focused: _lock_controls()
	_guest_status()

func _wait_for_release(now: int) -> bool:
	# A neutral command arms an unpaused host. Wait for an actual release,
	# retaining a slow neutral heartbeat on a long hold. A stall always
	# sends neutral at normal cadence, even if a key is still down.
	return not hosting and linked and release_required and not _neutral and not stalled \
		and not radar.armed and _sent>=0 and now-_sent<1000

func _guest_status() -> void:
	if stalled: status = "Signal stalled. Waiting for host…"
	elif radar.paused: status = "Host paused."
	elif not _guest_focused: status = "Return to the game to resume."
	elif release_required or not radar.armed: status = "Release controls to start."
	else: status = "Lantern connected."

func feed(move: Vector2, attack: bool, mend: bool) -> void:
	if not linked or hosting or not active: return
	if not _guest_focused or stalled or radar.paused: return
	if release_required:
		_neutral = move.is_zero_approx() and not attack and not mend
		return
	if not radar.armed: return
	_move = move.limit_length(1.0) if move.is_finite() else Vector2.ZERO
	_attack = _attack or attack
	_mend = _mend or mend
	_input_at = Time.get_ticks_msec()

func _close_socket() -> void:
	if _socket: _socket.disconnect_from_host()
	_socket = null
	_welcomed = false
	_serial = 0
	_incoming = 0
	_budget_at = 0
	_budget = 16.0
	_next = 0
	_sent = -1

# A peer can see an empty receive buffer before the OS reports the TCP
# close. Queue a final fixed-width frame for the next poll. If the socket
# has already gone away, normal error handling and the inactivity timer apply.
func _goodbye() -> PackedByteArray:
	var final := PackedByteArray()
	final.resize(SURVEY if hosting else COMMAND)
	final.encode_u32(0,GOODBYE)
	final.encode_u32(4,_serial+1)
	return final

func stop(reason: String = "Disconnected.", notify_peer: bool=true) -> void:
	if notify_peer and linked and _socket and _socket.get_status()==StreamPeerTCP.STATUS_CONNECTED:
		_socket.put_partial_data(_goodbye())
	if _ally and _ally.remote_control: _ally.stop()
	if route: route.close()
	route=null
	if _server: _server.stop()
	_server = null
	_close_socket()
	_ally = null
	_owner = 0
	linked = false
	active = false
	hosting = false
	code = ""
	address = ""
	_refused = 0
	_armed = false
	_suspended = true
	_attack = false
	_mend = false
	_move = Vector2.ZERO
	_input_at = -1
	stalled = false
	release_required = false
	_neutral = false
	_guest_focused = true
	_stamp = ""
	radar = {}
	status = reason

func _reject() -> void:
	if linked or not hosting:
		stop("Disconnected. Check the address and code.")
		return
	_close_socket()
	_refused += 1
	if _refused>=4:
		stop("Too many failed joins. Start a new invite.")
	else:
		status = "Join failed. Still waiting for your friend."

func poll(s: State, couch: Couch, paused: bool) -> void:
	if not active: return
	var now := Time.get_ticks_msec()
	# Detect the gap before draining either transport. A burst of queued
	# surveys must not revive a touch or a pending cast from before it.
	if linked and not hosting and not stalled and now-_last>IDLE_MS:
		_lock_controls()
		stalled = true
		_guest_status()
	if hosting:
		if not s or s.get_instance_id()!=_owner or couch!=_ally or (linked and not _ally.remote_control):
			stop("Record changed. Invite closed.")
			return
		if not linked and couch.enabled:
			stop("Local co-op is active.")
			return
		if not linked and now-_start>LOBBY_MS:
			stop("Invite expired.")
			return
		var frozen := paused or s.mode=="arena" or s.hp<=0
		if _suspended!=frozen or (linked and now-_last>IDLE_MS):
			_ally.release()
			_armed = false
		_suspended = frozen
		if not _socket and _server and _server.is_connection_available():
			_socket = _server.take_connection()
			_last = now
			if _socket and (not private_ip(_socket.get_connected_host()) or (_socket.get_connected_host()=="127.0.0.1")!=(address=="127.0.0.1")):
				_reject()
				return
	if route:
		_through_relay(s,couch,now)
		return
	if not _socket: return
	var socket_state:=_socket.poll()
	if socket_state!=OK or now-_last>LOST_MS or _socket.get_status() in [StreamPeerTCP.STATUS_ERROR,StreamPeerTCP.STATUS_NONE]:
		_reject()
		return
	if _socket.get_status()!=StreamPeerTCP.STATUS_CONNECTED: return
	if not _welcomed:
		_socket.set_no_delay(true)
		_welcomed = true
	var count := COMMAND if hosting else SURVEY
	var available := _socket.get_available_bytes()
	# A bounded receive window and per-connection budget also work when
	# a guest sends far more commands than the simulation could consume.
	_budget = minf(16.0,_budget+maxi(0,now-_budget_at)*0.045)
	_budget_at = now
	if available<0 or available>count*16:
		_reject()
		return
	while available>=count:
		if _budget<1.0:
			_reject()
			return
		_budget -= 1.0
		var result := _socket.get_partial_data(count)
		if result[0]==OK and result[1].size()==count and linked and result[1].decode_u32(0)==GOODBYE and result[1].decode_u32(4)==_incoming+1:
			stop("Your friend left the link.",false)
			return
		if result[0]!=OK or result[1].size()!=count or not _receive(result[1],s):
			_reject()
			return
		_last = now
		available -= count
	if now<_next or (hosting and not linked) or (not hosting and not linked and _sent>=0) or _wait_for_release(now): return
	_next = now+(80 if hosting else 45)
	if now-_input_at>IDLE_MS:
		_move = Vector2.ZERO
		_attack = false
		_mend = false
	_serial += 1
	var packet := _survey(s) if hosting else _command()
	var sent := _socket.put_partial_data(packet)
	if sent[0]!=OK or sent[1]!=packet.size():
		_reject()
		return
	_sent = now

func _command() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(COMMAND)
	data.encode_u32(0,MAGIC)
	data.encode_u32(4,_serial)
	if not linked:
		data.encode_u32(8,int(code))
	else:
		data.encode_s8(12,roundi(100.0*_move.x))
		data.encode_s8(13,roundi(100.0*_move.y))
		data[14] = int(_attack)+2*int(_mend)
		if release_required and _neutral and not stalled and not radar.paused:
			release_required = false
			_neutral = false
			_guest_status()
	_attack = false
	_mend = false
	return data

func _receive(data: PackedByteArray,s: State) -> bool:
	if data.size()!=(COMMAND if hosting else SURVEY): return false
	if data.decode_u32(0)!=MAGIC or data.decode_u32(4)!=_incoming+1: return false
	_incoming+=1
	if hosting:
		if not linked:
			if route:return false
			if data.decode_u32(8)!=int(code) or data.decode_u32(12)!=0 or not _ally.invite(s): return false
			if _server: _server.stop()
			_server = null
			linked = true
			code = ""
			status = "Lantern connected."
			return true
		var axis := Vector2(data.decode_s8(12),data.decode_s8(13))*0.01
		if data.decode_u32(8)!=0 or data[15]!=0 or data[14]>3 or axis.length_squared()>1.015: return false
		if not _suspended:
			if axis.is_zero_approx() and data[14]==0: _armed = true
			if _armed: _ally.steer(axis,(data[14]&1)!=0,(data[14]&2)!=0)
		return true
	if data[8]>1 or data[9]>100 or data[10]>8 or data[11]>12 or data[101]>1: return false
	var threats: Array[Vector2] = []
	for i in data[10]:
		var p := _point(data,115+i*4)
		if p.length()>10.0: return false
		threats.append(p)
	var pilot := _point(data,12)
	var spirit := _point(data,16)
	if pilot.length()>0.75 or spirit.length()>6.0: return false
	var cells := data.slice(20,101)
	for value in cells:
		if value>4: return false
	if not linked or data[8] or (not data[101] and radar.armed):
		_lock_controls()
	stalled = false
	radar = {"armed":bool(data[101]),"pilot":pilot,"spirit":spirit,"hp":int(data[9]),"paused":bool(data[8]),"threats":threats,"cooldown":int(data[11]),"cells":cells}
	if not data[8] and data[101] and data.decode_u16(102)==Result.TAG:
		if data[CUE]==CUE_TAG:
			_read_cues(data)
		radar.mend = Result.read(data,Result.MEND)
		radar.cast = Result.read(data,Result.CAST)
		if data[Result.SLOT]>0 and data[Result.SLOT]<=threats.size() and not radar.cast.is_empty():
			radar.cast.slot = data[Result.SLOT]-1
	linked = true
	code = ""
	_guest_status()
	return true

func _read_cues(data: PackedByteArray) -> void:
	var aid := data[CUE+1]
	if aid<=Aid.CHARGING and radar.cooldown==0:
		radar.aid = aid
	var slot := data[CUE+2]-1
	var kind := data[CUE+3]
	if slot>=0 and slot<radar.threats.size() and kind>0 and kind<ATTACKS.size() and data[CUE+4]>0:
		radar.warning = {"slot":slot,"label":ATTACKS[kind],"remaining":data[CUE+4]/255.0}

func _mend_window(s: State) -> Aid:
	# The survey is advice only. The host checks the actual press in Couch.
	if _ally._wind>0:return Aid.CHARGING
	if s.hp>=s.max_hp:return Aid.FULL
	if _ally.pos.distance_to(s.pos)>2.5:return Aid.FAR
	if not Couch.Space.visible(s,_ally.pos,s.pos):return Aid.COVER
	return Aid.READY

static func _point(data: PackedByteArray,i: int) -> Vector2:
	return Vector2(data.decode_s16(i),data.decode_s16(i+2))/100.0

static func _place(data: PackedByteArray,i: int,p: Vector2) -> void:
	data.encode_s16(i,roundi(p.x*100))
	data.encode_s16(i+2,roundi(p.y*100))

func _survey(s: State) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(SURVEY)
	out.encode_u32(0,MAGIC)
	out.encode_u32(4,_serial)
	out[8] = int(_suspended)
	out[101] = int(_armed)
	out[9] = clampi(roundi(100.0*s.hp/maxf(1.0,s.max_hp)),0,100)
	out[11] = clampi(ceili(_ally._mend_at-s.elapsed),0,12)
	if _suspended: return out
	# Optional outcomes use only the old gap between the arm flag and threats.
	out.encode_u16(102,Result.TAG)
	_ally.mend_result.write(out,Result.MEND,s.elapsed)
	_ally.cast_result.write(out,Result.CAST,s.elapsed)
	var origin := Vector2i(s.pos.round())
	_place(out,12,s.pos-Vector2(origin))
	var local := _ally.pos-Vector2(origin)
	_place(out,16,local.limit_length(5.5))
	var stamp := "%s/%s/%s/%s/%s/%s/%s" % [s.mode,s.place,s.floor_no,origin,s.blocks.size(),s.depleted.size(),s.day]
	if stamp!=_stamp:
		_stamp = stamp
		_tiles.resize(81)
		for i in 81:
			var at := origin+Vector2i(i%9-4,i/9-4)
			var ground := str(s.tile(at).get("ground",""))
			_tiles[i] = 2 if ground=="water" else 1 if s.blocked(at) else 3 if ground=="road" else 4 if ground=="hazard" else 0
	for i in 81: out[20+i]=_tiles[i]
	var soonest := INF
	if _armed:
		out[CUE] = CUE_TAG
		out[CUE+1] = _mend_window(s)
	for mob: Dictionary in s.battle.get("mobs",[]):
		if out[10]>=8: break
		if mob.hp<=0 or not mob.active or mob.get("fleeing",false) or s.pos.distance_to(mob.p)>5.0: continue
		_place(out,115+4*out[10],mob.p-Vector2(origin))
		out[10]+=1
		# The warning tracks a particular visible slot on this survey only.
		# A closer creature can be less urgent than one about to strike.
		var tell := float(mob.get("tell",0.0))
		var duration := float(mob.get("tell_total",0.0))
		if _armed and tell>0 and tell<soonest and duration>=tell and is_finite(duration) and mob.get("stun",0.0)<=0:
			soonest = tell
			out[CUE+2] = out[10]
			out[CUE+3] = 2 if mob.get("line",false) else 3 if mob.get("role","")=="slam" else 1
			out[CUE+4] = clampi(ceili(255.0*tell/duration),1,255)
		if out[Result.CAST] in [Result.CHARGING,Result.HIT] and mob.get("id","")==_ally.cast_result.target:
			out[Result.SLOT] = out[10]
	return out
