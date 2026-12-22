extends SceneTree
## A real process participating in the isolated localhost transport fixture.
const Relay = preload("res://multiplayer/relay.gd")
var net = Relay.new()
var failed: Array[String] = []
var started := 0
var host_intervals: Array[float] = []
var previous_tick := 0

func check(value: bool, message: String) -> void:
	if not value:
		failed.append(message)

func _initialize() -> void:
	_run.call_deferred()

func wait_frame() -> void:
	await create_timer(0.016).timeout
	net.poll(0.016)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var role := args[0] if args.size() > 0 else ""
	var port := int(args[1]) if args.size() > 1 else 0
	var address := args[2] if args.size() > 2 else "127.0.0.1"
	started = Time.get_ticks_msec()
	if role == "host":
		check(net.host(port,address) == OK,"host bind")
		print("PAIR_READY")
		previous_tick = Time.get_ticks_msec()
		var initial_rejected := -1
		while Time.get_ticks_msec()-started < 14000:
			await wait_frame()
			var now := Time.get_ticks_msec()
			if initial_rejected < 0 and now - started >= 700:
				initial_rejected = net.rejected
			host_intervals.append(float(now - previous_tick))
			previous_tick = now
		host_intervals.sort()
		var p95 := host_intervals[mini(host_intervals.size()-1, floori(host_intervals.size()*0.95))] if not host_intervals.is_empty() else -1.0
		print("PAIR_HOST ",JSON.stringify({"rejected":net.rejected,"initial_rejected":initial_rejected,"received":net.received,"sent":net.sent,"position":[net.position.x,net.position.y],"tick_interval_p95_ms":p95,"ticks":host_intervals.size(),"errors":failed}))
	else:
		check(net.join(port,address) == OK,"join socket")
		var first := false
		var second := false
		var moved := false
		var rtt := -1.0
		var next_ping := 0
		var closed := false
		var rejoined := false
		var until := Time.get_ticks_msec()
		while Time.get_ticks_msec()-started < 11500:
			await wait_frame()
			var elapsed := Time.get_ticks_msec()-started
			if net.connected and not closed:
				first = true
				if elapsed < 2500:
					net.move(Vector2.RIGHT)
					if elapsed >= next_ping:
						net.ping()
						next_ping = elapsed + 250
					moved = moved or net.position.x > 0.02
					if net.rtt_ms >= 0.0:
						rtt = net.rtt_ms
			if elapsed > 3000 and not closed:
				closed = true
				net.close()
				until = Time.get_ticks_msec()
			if closed and not rejoined and Time.get_ticks_msec()-until > 3500:
				rejoined = true
				net = Relay.new()
				check(net.join(port,address) == OK,"rejoin socket")
			if rejoined and net.connected:
				second = true
		check(first,"first connection")
		check(moved,"host-authoritative position changed")
		check(rtt >= 0.0,"ping round trip")
		check(second,"reconnection")
		print("PAIR_CLIENT ",JSON.stringify({"first":first,"moved":moved,"rtt_ms":rtt,"rejoined":second,"errors":failed}))
	net.close()
	quit(0 if failed.is_empty() else 1)
