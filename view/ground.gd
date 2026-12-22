extends Node2D
## Retain the ground drawing commands across frames. The child translates by
## the same camera as Field. Its props join the global depth pass above it.

const Art = preload("res://art/environment.gd")
const Stonework = preload("res://view/stonework.gd")
const Grid = preload("res://view/grid.gd")
const State = preload("res://core/state.gd")
const Entry = Grid.Entry

const SHORE := Color("91dfcc8a")
const BANK := Color("1b21398c")
const WALL := Color("131326ae")
const VERGE := Color("3c353d52")
const DUST := Color("f4d69266")

var props: Array[Grid.Entry] = []
var cells: Dictionary[Vector2i, Grid.Entry] = {}
var water: Array[Grid.Entry] = []
var lamps: Array[Vector2] = []
var paper: Art

var _frame := Rect2()
var _mode := ""
var _key := ""
var _season: int
var _healed: bool
var _warded: bool

func refresh(s: State, world: RefCounted, grid: Grid, light: Color) -> void:
	position = -grid.eye
	self_modulate = light
	var season := int((s.day - 1) / 7.0) % 4
	var healed: bool = s.flags.get("law", "") == "heal"
	var warded: bool = s.flags.get("law", "") == "haven"
	var key := "%s:%s:%d:%d:%d" % [s.mode, s.place, s.floor_no, s.seed_value, s.cycle]
	key += ":%d:%d" % [s.region if s.mode == "dungeon" else 0, int(s.flags.get("rift_tier", 1))]
	if _key == key and _frame.encloses(grid.rect) and _season == season and _healed == healed and _warded == warded:
		return
	_key = key
	_season = season
	_healed = healed
	_warded = warded
	_mode = s.mode
	cells.clear()
	props.clear()
	water.clear()
	lamps.clear()
	_frame = grid.rect.grow(48)
	# Include the offscreen feet of tall trees. Buildings are handled separately.
	var full := _frame.grow_individual(44, 26, 44, 92)
	for p: Vector2i in grid.cells(full):
		var tile: Dictionary = world.tile(p)
		var variant := p.x + 1 if s.mode == "room" and tile.ground == "road" else absi(hash(p))
		var q := grid.raw(p)
		var cell := Entry.new(Entry.Kind.PROP, q, p, tile.ground, tile.region, tile, variant)
		cells[p] = cell
		if cell.id in ["water", "hazard"]:
			water.append(cell)
		if not tile.object.is_empty():
			props.append(Entry.new(Entry.Kind.PROP, q, p, tile.object, tile.region, tile, variant))
	if _mode == "dungeon" and s.region == 0:
		for p: Vector2i in cells:
			var below := p + Vector2i.DOWN
			if cells[p].id == "wall" and posmod(p.x, 4) == 1 and cells.has(below) and cells[below].id != "wall":
				lamps.append(cells[p].foot + Vector2(0,5))
	queue_redraw()

func _draw() -> void:
	for cell: Grid.Entry in cells.values():
		var tint := Color.WHITE
		if _mode not in ["field", "shadow_field"] and cell.id == "wall":
			# Let hidden masonry recede into darkness. Only the first wall
			# beside walkable ground needs a full silhouette.
			if _enclosed(cell.cell):
				draw_rect(Rect2(cell.foot - Vector2(16,16), Vector2(32,32)), Color("131124"))
				continue
			tint = Color("d5d2ee")
		elif _mode == "shadow_field":
			tint = Color("d8c5ec")
		elif cell.region == 0 and _mode == "field" and cell.id == "grass":
			tint = [Color.WHITE, Color("f7efd5"), Color("eeb7a3"), Color("cee8ff")][_season]
		elif _warded and cell.id == "road" and _mode == "field":
			tint = Color("b6ffea")
		elif cell.region == 1 and _healed:
			tint = Color("cdffc3")
		var tile_id: String = "stone" if _mode == "shadow_field" and cell.id == "wall" else cell.id
		paper.draw_tile(self, cell.foot, tile_id, cell.region, cell.variant, "field" if _mode == "shadow_field" else _mode, tint)
	for cell: Grid.Entry in cells.values():
		if _mode in ["field", "shadow_field"]:
			_borders(cell)
			if _mode == "shadow_field":
				if cell.id == "wall":
					_shadow_wall(cell)
				else:
					_shadow_detail(cell)
		elif cell.id != "wall":
			_room_edges(cell)
		if _mode == "dungeon":
			Stonework.detail(self, cells, cell)

## Boundary rock uses a dark diamond with a lit rim to read as impassable.
func _shadow_wall(cell: Grid.Entry) -> void:
	var p := cell.foot
	var diamond := PackedVector2Array([p + Vector2(0, -16), p + Vector2(32, 0),
			p + Vector2(0, 16), p + Vector2(-32, 0)])
	draw_colored_polygon(diamond, Color("1b142bd9"))
	draw_polyline(PackedVector2Array([diamond[3], diamond[0], diamond[1]]), Color("9a83bd"), 1.0)

## Sparse mineral seams help distinguish this plane while leaving enemies and
## walkable ground legible. Their positions derive from the tile coordinate.
func _shadow_detail(cell: Grid.Entry) -> void:
	if cell.id in ["water", "hazard"] or cell.variant % 5 != 0:
		return
	var p := cell.foot + Vector2((cell.variant % 17) - 8, (cell.variant % 7) - 3)
	var seam := Color("bda5e68c")
	draw_line(p + Vector2(-5, 1), p + Vector2(1, -2), seam, 1.0)
	draw_line(p + Vector2(1, -2), p + Vector2(6, 0), seam, 1.0)
	if cell.variant % 3 == 0:
		draw_rect(Rect2(p + Vector2(2, -2), Vector2(2, 1)), Color("ead6ff"))

func _touches(p: Vector2i, id: String) -> bool:
	return cells.has(p) and cells[p].id == id

func _enclosed(p: Vector2i) -> bool:
	return _touches(p + Vector2i.LEFT, "wall") and _touches(p + Vector2i.RIGHT, "wall") \
			and _touches(p + Vector2i.UP, "wall") and _touches(p + Vector2i.DOWN, "wall")

func _room_edges(cell: Grid.Entry) -> void:
	var corner := cell.foot - Vector2(16, 16)
	if _touches(cell.cell + Vector2i.UP, "wall"):
		draw_rect(Rect2(corner, Vector2(32, 4)), WALL)
	if _touches(cell.cell + Vector2i.LEFT, "wall"):
		draw_rect(Rect2(corner, Vector2(3, 32)), WALL)
	if _touches(cell.cell + Vector2i.DOWN, "wall"):
		draw_rect(Rect2(corner + Vector2(0, 30), Vector2(32, 2)), WALL)
	if _touches(cell.cell + Vector2i.RIGHT, "wall"):
		draw_rect(Rect2(corner + Vector2(30, 0), Vector2(2, 32)), WALL)

## Four hand-dithered transitions from the path or bank into nearby terrain.
## Only decorate the near side, so a shared edge is never shaded twice.
func _borders(cell: Grid.Entry) -> void:
	if cell.id not in ["water", "road"]:
		return
	var wet := cell.id == "water"
	var offset := cell.foot
	for i in 4:
		var neighbor: Vector2i = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT][i]
		var other := cell.cell + neighbor
		if not cells.has(other) or cells[other].id == cell.id:
			continue
		var start: Vector2 = [Vector2(0, -16), Vector2(32, 0), Vector2(0, 16), Vector2(-32, 0)][i]
		var step: Vector2 = [Vector2(2, 1), Vector2(-2, 1), Vector2(-2, -1), Vector2(2, -1)][i]
		var inward: Vector2 = [Vector2(-2, 1), Vector2(-2, -1), Vector2(2, -1), Vector2(2, 1)][i]
		var seed_bits := cell.variant >> (i * 3)
		for j in 16:
			var point := offset + start + step * j
			var bit := (seed_bits >> j) & 3
			draw_rect(Rect2(point, Vector2(2, 2 if wet else 1)), BANK if wet else VERGE)
			if bit == 0:
				draw_rect(Rect2(point + inward * 2, Vector2(4, 1)), SHORE if wet else DUST)
			elif bit == 1:
				draw_rect(Rect2(point - inward, Vector2(3, 1)), BANK if wet else DUST)
