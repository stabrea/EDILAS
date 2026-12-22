extends SceneTree
const Field = preload("res://multiplayer/render_gate.gd")
const Session = preload("res://core/session.gd")
const Actors = preload("res://actors/actors.gd")
const Grid = preload("res://view/grid.gd")
var failures := 0
var checks := 0
func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)
func _initialize() -> void:
	call_deferred("run_test")
func run_test() -> void:
	var session := Session.new()
	session.begin(1, 1927, 0)
	var field := Field.new()
	root.add_child(field)
	field.bind(session.world, Actors.new(), session.combat, session.craft, session.puzzle)
	var snapshot: PackedByteArray = var_to_bytes([session.s.pos, session.s.bag, session.s.flags, session.s.social, session.s.craft])
	field.refresh(session.s, {}, "", Vector2i.ZERO, true, true)
	field.set_peer_position(Vector2(2, 2))
	field._collect()
	var peers: Array = field._visible_rows.filter(func(e): return e.kind == Grid.Entry.Kind.NPC and e.id == "marcus" and e.data.get("pos", Vector2.INF) == Vector2(2, 2))
	check(peers.size() == 1, "one peer at host-authoritative position")
	check(field._visible_rows.filter(func(e): return e.kind == Grid.Entry.Kind.HERO).size() == 1, "one local hero")
	var sorted := true
	for i: int in range(1, field._visible_rows.size()):
		if Grid.Entry.before(field._visible_rows[i], field._visible_rows[i - 1]):
			sorted = false
	check(sorted, "peer shares foot depth ordering")
	field.set_peer_position(Vector2(INF, 1))
	check(field.peer_position == Vector2(2, 2), "reject nonfinite position")
	field.set_peer_position(Vector2(2, 2), false)
	field._collect()
	check(field._visible_rows.filter(func(e): return e.kind == Grid.Entry.Kind.NPC and e.id == "marcus" and e.data.get("pos", Vector2.INF) == Vector2(2, 2)).is_empty(), "disconnect removes transient peer")
	check(snapshot == var_to_bytes([session.s.pos, session.s.bag, session.s.flags, session.s.social, session.s.craft]), "peer did not mutate durable state")
	if "--capture" in OS.get_cmdline_user_args():
		field.set_peer_position(Vector2(2, 2))
		await process_frame
		await process_frame
		var img := root.get_texture().get_image()
		check(img.save_png("/tmp/edilas-network-render-gate.png") == OK, "render capture")
	field.queue_free()
	await process_frame
	print("Network render gate %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
