extends SceneTree
## Protocol unit coverage. No sockets, saves, or object deserialization.
const Protocol = preload("res://multiplayer/protocol.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("PROTOCOL FAIL " + label)

func reject(msg: Dictionary, label: String) -> void:
	check(Protocol.encode(msg).is_empty(), "encode rejects " + label)
	check(Protocol.decode(JSON.stringify(msg).to_utf8_buffer()).is_empty(), "decode rejects " + label)

func equivalent(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for key: Variant in a:
		if not b.has(key):
			return false
		if typeof(a[key]) in [TYPE_INT, TYPE_FLOAT] and typeof(b[key]) in [TYPE_INT, TYPE_FLOAT]:
			if not is_equal_approx(float(a[key]),float(b[key])):
				return false
		elif a[key] != b[key]:
			return false
	return true

func _initialize() -> void:
	var valid: Array[Dictionary] = [
		{"v":1,"t":"hello","nonce":1},
		{"v":1,"t":"hello","nonce":2147483647},
		{"v":1,"t":"input","seq":0,"dx":0.0,"dy":0.0},
		{"v":1,"t":"input","seq":2147483647,"dx":-1.0,"dy":0.0},
		{"v":1,"t":"input","seq":12,"dx":0.6,"dy":0.8},
		{"v":1,"t":"welcome","id":1,"x":-64.0,"y":64.0},
		{"v":1,"t":"welcome","id":2,"x":0.0,"y":0.0},
		{"v":1,"t":"state","seq":12,"x":3.25,"y":-4.5},
		{"v":1,"t":"ping","seq":0},
		{"v":1,"t":"pong","seq":2147483647}
	]
	for msg: Dictionary in valid:
		var bytes: PackedByteArray = Protocol.encode(msg)
		check(not bytes.is_empty(), "valid encoding " + str(msg))
		check(equivalent(Protocol.decode(bytes),msg), "valid roundtrip " + str(msg))
	for msg: Dictionary in [
		{}, {"v":2,"t":"ping","seq":0}, {"v":0,"t":"ping","seq":0},
		{"v":"1","t":"ping","seq":0}, {"v":true,"t":"ping","seq":0},
		{"v":1,"t":"bogus","seq":0}, {"v":1,"t":"ping"},
		{"v":1,"t":"ping","seq":0,"extra":true}, {"v":1,"t":"ping","seq":-1},
		{"v":1,"t":"pong","seq":2147483648}, {"v":1,"t":"ping","seq":1.5},
		{"v":1,"t":"ping","seq":true}, {"v":1,"t":"hello","nonce":0},
		{"v":1,"t":"hello","nonce":2147483648}, {"v":1,"t":"hello","nonce":"1"},
		{"v":1,"t":"input","seq":0,"dx":1.1,"dy":0},
		{"v":1,"t":"input","seq":0,"dx":1,"dy":1},
		{"v":1,"t":"input","seq":0,"dx":true,"dy":0},
		{"v":1,"t":"input","seq":0,"dx":"0","dy":0},
		{"v":1,"t":"welcome","id":0,"x":0,"y":0},
		{"v":1,"t":"welcome","id":3,"x":0,"y":0},
		{"v":1,"t":"welcome","id":1,"x":64.01,"y":0},
		{"v":1,"t":"state","seq":0,"x":0,"y":-64.01},
		{"v":1,"t":"state","seq":0,"x":null,"y":0},
		{"v":1,"t":"state","seq":0,"x":[],"y":0}
	]:
		reject(msg,str(msg))
	for raw: String in ["", "null", "[]", "true", "not-json", "{", "{\"v\":1,\"t\":\"ping\",\"seq\":0} trailing", "{\"v\":1,\"t\":\"ping\",\"seq\":0,\"x\":" + "0".repeat(600) + "}"]:
		check(Protocol.decode(raw.to_utf8_buffer()).is_empty(), "invalid raw " + raw.left(32))
	for value: float in [NAN, INF, -INF]:
		check(Protocol.encode({"v":1,"t":"input","seq":0,"dx":value,"dy":0.0}).is_empty(),"reject nonfinite movement")
		check(Protocol.encode({"v":1,"t":"state","seq":0,"x":value,"y":0.0}).is_empty(),"reject nonfinite position")
	var obj := RefCounted.new()
	check(Protocol.encode({"v":1,"t":"ping","seq":obj}).is_empty(),"reject object on encode")
	print("LAN protocol checks %d, failures %d" % [checks,failures])
	quit(0 if failures == 0 else 1)
