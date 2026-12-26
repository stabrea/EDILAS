extends RefCounted
## Directions use the generated floor, including reflected and turned layouts.
const Rooms = preload("res://world/rooms.gd")

static func spawn_direction(rooms: Rooms) -> Vector2i:
	return rooms.entry_passage if rooms else Vector2i.ZERO

static func approach(anchor: Dictionary, rooms: Rooms) -> Vector2i:
	if not rooms or rooms.entry_passage == Vector2i.ZERO:
		return Vector2i.ZERO
	match anchor.get("kind",""):
		"stairs":
			return rooms.stair_passage
		"exit":
			# In the deeper galleries the lift is itself the spawn cell.
			var delta := Vector2i(rooms.start) - Vector2i(anchor.p)
			return delta.sign() if delta != Vector2i.ZERO else rooms.entry_passage
	return Vector2i.ZERO
