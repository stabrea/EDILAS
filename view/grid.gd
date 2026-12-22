extends RefCounted
## All canvas positions in this file are in native art pixels.
## Scale is applied once by Field; mouse positions are unscaled before picking.

const ZOOM := 2.0
const LIFT := [0, 2, 22, 42]

var iso: bool = true
var zoom := ZOOM
var size := Vector2(640, 360)
var eye := Vector2.ZERO
var rect := Rect2(Vector2.ZERO, size)

func frame(position: Vector2, overhead: bool, screen_size: Vector2) -> void:
	iso = not overhead
	size = screen_size / zoom
	# Round the camera, not the character's position in the simulation. Apply the
	# same offset to all layers, including hit visualization and construction.
	eye = raw(position).round() - (size * 0.5).round()
	rect = Rect2(eye, size)

func raw(tile: Vector2) -> Vector2:
	if iso:
		return Vector2((tile.x - tile.y) * 32.0, (tile.x + tile.y) * 16.0)
	return tile * 32.0

func inverse(px: Vector2) -> Vector2:
	if iso:
		return Vector2(px.x / 64.0 + px.y / 32.0, px.y / 32.0 - px.x / 64.0)
	return px / 32.0

func to_canvas(tile: Vector2) -> Vector2:
	return raw(tile) - eye

func project(tile: Vector2) -> Vector2:
	return to_canvas(tile) * zoom

func unproject(screen: Vector2) -> Vector2:
	return inverse(screen / zoom + eye)

func direction(screen_axis: Vector2) -> Vector2:
	return inverse(screen_axis).normalized()

## Enumerate only visible rows. In the diamond grid, u and v have the same
## parity. The arithmetic right shift handles negative chunk coordinates.
func cells(bounds: Rect2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var first := Vector2i(inverse_row(bounds.position).floor())
	var last := Vector2i(inverse_row(bounds.end).ceil())
	for v in range(first.y, last.y + 1):
		if iso:
			var u: int = first.x + ((first.x ^ v) & 1)
			while u <= last.x:
				out.append(Vector2i((v + u) >> 1, (v - u) >> 1))
				u += 2
		else:
			for u in range(first.x, last.x + 1):
				out.append(Vector2i(u, v))
	return out

func inverse_row(pixel: Vector2) -> Vector2:
	return Vector2(pixel.x / 32.0, pixel.y / (16.0 if iso else 32.0))

## One sort for props, actors and construction from *all* chunks. A tall
## structure does not move forward or backward just because it is tall.
## Ties use local kind (then x) to make coincident doorways readable.
class Entry:
	enum Kind { PROP, STACK, NPC, ENEMY, FRIEND, HERO }
	var kind: Kind
	var foot: Vector2
	var cell: Vector2i
	var id: String
	var region: int
	var data: Dictionary
	var variant: int

	func _init(type: Kind, base: Vector2, tile: Vector2i, art: String, area: int,
			info: Dictionary = {}, style: int = 0) -> void:
		kind = type
		foot = base
		cell = tile
		id = art
		region = area
		data = info
		variant = style

	static func before(a: Entry, b: Entry) -> bool:
		if a.foot.y != b.foot.y:
			return a.foot.y < b.foot.y
		if a.kind != b.kind:
			return a.kind < b.kind
		if a.foot.x != b.foot.x:
			return a.foot.x < b.foot.x
		return a.id < b.id

## A projected bounding test, independent of physical collisions. The actor's
## silhouette extends upwards from their foot. The occluder's roof is anchored
## at the *same* depth as its ground floor. Soften the change at the sides.
static func opacity(offset: Vector2, half_width: float, rise: float) -> float:
	if offset.y <= 0.0:
		return 1.0
	var side := smoothstep(half_width + 4.0, half_width + 19.0, absf(offset.x))
	var top := smoothstep(rise, rise + 10.0, offset.y)
	return lerpf(0.28, 1.0, maxf(side, top))
