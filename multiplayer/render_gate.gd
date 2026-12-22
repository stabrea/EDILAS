extends "res://view/field.gd"
## Internal rendering fixture for transient peer movement, never save data.
const PeerGrid = preload("res://view/grid.gd")
var peer_active := false
var peer_position := Vector2.ZERO

func set_peer_position(position: Vector2, active: bool = true) -> void:
	if not is_finite(position.x) or not is_finite(position.y):
		return
	peer_position = position
	peer_active = active
	queue_redraw()

func _collect() -> void:
	super._collect()
	if not peer_active or _s == null or _s.mode != "field":
		return
	var stride_data: Dictionary = _motion.stride(_grid, "network_test_peer", peer_position)
	var foot: Vector2 = _grid.to_canvas(peer_position)
	_visible_rows.append(PeerGrid.Entry.new(PeerGrid.Entry.Kind.NPC, foot,
		Vector2i(peer_position.round()), "marcus", _s.region, stride_data))
	_visible_rows.sort_custom(PeerGrid.Entry.before)
