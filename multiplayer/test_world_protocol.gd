extends SceneTree
const Protocol = preload("res://multiplayer/world_protocol.gd")
const Relay = preload("res://multiplayer/world_dual_relay.gd")
const Body = preload("res://combat/space.gd")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
func _initialize() -> void:
	var valid := {"v":2,"t":"welcome","id":2,"x":1.0,"y":2.0,"hx":3.0,"hy":4.0,"seed":1927}
	check(not Protocol.encode(valid).is_empty(),"dual welcome accepted")
	var decoded := Protocol.decode(Protocol.encode(valid))
	check(int(decoded.seed) == 1927 and decoded.hx == 3.0,"world identity and host coordinate")
	for field: String in ["hx","hy","seed"]:
		var bad := valid.duplicate()
		bad.erase(field)
		check(Protocol.encode(bad).is_empty(),"missing field " + field)
	var bad := valid.duplicate()
	bad.v = 1
	check(Protocol.encode(bad).is_empty(),"reject wrong protocol")
	bad = valid.duplicate()
	bad.hx = 100001
	check(Protocol.encode(bad).is_empty(),"reject excessive coordinate")
	bad = valid.duplicate()
	bad["archive"] = "slot"
	check(Protocol.encode(bad).is_empty(),"reject extra data")
	check(Protocol.decode(PackedByteArray([123,125])).is_empty(),"reject malformed shape")
	var net := Relay.new()
	net.configure(1927)
	check(Body.fits(net.session.s,net.host_position),"host starts on real terrain")
	check(Body.fits(net.session.s,net.position),"guest starts on real terrain")
	var original := net.host_direction
	net.move_host(Vector2(INF,0))
	check(net.host_direction == original,"reject nonfinite input")
	net.move_host(Vector2(12,0))
	check(is_equal_approx(net.host_direction.length(),1.0),"clamp speed")
	net.close()
	print("Dual world protocol %d checks %d failures" % [checks,failures])
	quit(1 if failures else 0)
