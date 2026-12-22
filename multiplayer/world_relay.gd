extends "res://multiplayer/relay.gd"
## Test adapter only. The host owns a disposable seeded world and collision.
const Session = preload("res://core/session.gd")
const Body = preload("res://combat/space.gd")
var session = Session.new()
var world_ready := false

func configure(seed_value: int) -> void:
	session.begin(1, seed_value, 1)
	session.s.unlocked = 6
	position = session.world.spawn()
	world_ready = true

func _fits(p: Vector2) -> bool:
	if not world_ready or not is_finite(p.x) or not is_finite(p.y):
		return false
	var moved := Body.move_safe(session.s, position, p - position)
	return moved.distance_squared_to(p) < 0.000001
