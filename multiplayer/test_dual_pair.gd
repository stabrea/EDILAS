extends SceneTree
## Isolated two-process actual terrain collision and reconnection check.
const WorldRelay = preload("res://multiplayer/world_dual_relay.gd")
const Body = preload("res://combat/space.gd")
const Field = preload("res://multiplayer/render_gate.gd")
const Actors = preload("res://actors/actors.gd")
const Grid = preload("res://view/grid.gd")
var net = WorldRelay.new()
var errors: Array[String] = []
func check(ok: bool, what: String) -> void:
	if not ok: errors.append(what)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var role := args[0]
	var port := int(args[1])
	var started := Time.get_ticks_msec()
	net.configure(1927)
	check(Body.fits(net.session.s,net.position),"world spawn clear")
	if role == "host":
		check(net.host(port) == OK,"bind")
		# Find an actual solid terrain cell with a clear western approach.
		var wall := Vector2i.MAX
		for x in range(-12,13):
			for y in range(-12,13):
				var p := Vector2i(x,y)
				if net.session.blocked(p) and Body.fits(net.session.s,Vector2(p)+Vector2(-1,0)):
					wall = p
					break
			if wall != Vector2i.MAX: break
		check(wall != Vector2i.MAX,"actual world obstacle found")
		if wall != Vector2i.MAX: net.position = Vector2(wall) + Vector2(-1,0)
		var start: Vector2 = net.position
		var host_start: Vector2 = net.host_position
		net.move_host(Vector2.DOWN)
		var field := Field.new()
		root.add_child(field)
		field.bind(net.session.world, Actors.new(), net.session.combat, net.session.craft, net.session.puzzle)
		field.refresh(net.session.s, {}, "", Vector2i.ZERO, true, true)
		var unchanged: PackedByteArray = var_to_bytes([net.session.s.bag,net.session.s.craft])
		var intervals: Array[int] = []
		var last_tick := Time.get_ticks_msec()
		print("DUAL_READY")
		while Time.get_ticks_msec()-started < 12000:
			await create_timer(0.016).timeout
			net.poll(0.016)
			var now := Time.get_ticks_msec()
			intervals.append(now - last_tick)
			last_tick = now
		intervals.sort()
		check(net.host_position.distance_to(host_start) > 0.1,"host moved independently")
		check(Body.fits(net.session.s,net.host_position),"host fits world collision")
		check(net.position.x > start.x + 0.1,"guest moved on world terrain")
		check(net.position.x < float(wall.x)-0.5,"terrain stopped guest")
		check(Body.fits(net.session.s,net.position),"host position valid")
		net.session.s.pos = net.host_position
		field.refresh(net.session.s, {}, "", Vector2i.ZERO, true, true)
		check(field.project(net.host_position).distance_to(root.get_visible_rect().size / 2.0) < 3.0,"host camera follows host")
		field.set_peer_position(net.position)
		field._collect()
		var peer_rows: Array = field._visible_rows.filter(func(e): return e.kind == Grid.Entry.Kind.NPC and e.id == "marcus" and e.data.get("pos",Vector2.INF) == net.position)
		check(peer_rows.size() == 1,"rendered peer uses authoritative network position")
		check(field._visible_rows.filter(func(e): return e.kind == Grid.Entry.Kind.HERO).size() == 1,"one local hero")
		check(unchanged == var_to_bytes([net.session.s.bag,net.session.s.craft]),"network peer did not alter inventory")
		field.queue_free()
		print("DUAL_HOST ",JSON.stringify({"start":[start.x,start.y],"end":[net.position.x,net.position.y],"wall":[wall.x,wall.y],"received":net.received,"rejected":net.rejected,"tick_count":intervals.size(),"tick_p95_ms":intervals[floori(intervals.size()*0.95)] if not intervals.is_empty() else -1,"errors":errors}))
	else:
		check(net.join(port)==OK,"join")
		var first := false
		var second := false
		var saw_host_move := false
		var closed := false
		var resumed := false
		var observed_rtt := -1.0
		var next_ping := 0
		while Time.get_ticks_msec()-started < 10500:
			await create_timer(0.016).timeout
			net.poll(0.016)
			var t := Time.get_ticks_msec()-started
			if net.connected and not closed:
				first = true
				if net.host_position.distance_to(Vector2.ZERO) > 0.1: saw_host_move = true
				if t >= next_ping:
					net.ping()
					next_ping = t + 250
				if net.rtt_ms >= 0: observed_rtt = net.rtt_ms
				net.move(Vector2.RIGHT)
			if t > 3000 and not closed:
				net.close()
				closed = true
			if t > 6500 and not resumed:
				net = WorldRelay.new()
				net.configure(1927)
				check(net.join(port)==OK,"rejoin")
				resumed = true
			if resumed and net.connected:
				second = true
				net.move(Vector2.RIGHT)
		if net.connected:
			var guest_field := Field.new()
			root.add_child(guest_field)
			guest_field.bind(net.session.world, Actors.new(), net.session.combat, net.session.craft, net.session.puzzle)
			net.session.s.pos = net.position
			guest_field.refresh(net.session.s, {}, "", Vector2i.ZERO, true, true)
			check(guest_field.project(net.position).distance_to(root.get_visible_rect().size / 2.0) < 3.0,"guest camera follows guest")
			guest_field.set_peer_position(net.host_position)
			guest_field._collect()
			var host_rows: Array = guest_field._visible_rows.filter(func(e): return e.kind == Grid.Entry.Kind.NPC and e.id == "marcus" and e.data.get("pos",Vector2.INF) == net.host_position)
			check(host_rows.size() == 1,"guest view uses replicated host position")
			check(guest_field._visible_rows.filter(func(e): return e.kind == Grid.Entry.Kind.HERO).size() == 1,"guest owns one local hero")
			guest_field.queue_free()
		check(observed_rtt >= 0,"round trip measured")
		check(saw_host_move,"client received host movement")
		check(first,"initial join")
		check(second,"rejoin")
		print("DUAL_CLIENT ",JSON.stringify({"rtt_ms":observed_rtt,"first":first,"rejoined":second,"position":[net.position.x,net.position.y],"errors":errors}))
	net.close()
	quit(0 if errors.is_empty() else 1)
