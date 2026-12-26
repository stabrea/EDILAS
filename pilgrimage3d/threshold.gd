extends MeshInstance3D
## View-only cutaway. The field still owns the solid footprint, the action
## at the doorstep and the transition into the full, playable farmhouse.
const Props = preload("res://pilgrimage3d/props.gd")
const HINGE := Vector3(-.44,0,1.47)
const STEP := Vector2(0,1.7)

var _hinge := Node3D.new()
var _room := Node3D.new()
var _front: MeshInstance3D
var _east: MeshInstance3D
var _west: MeshInstance3D
var _open := 0.0
var _revealed := false

func assemble(parts: Dictionary) -> void:
	mesh = parts.Footing
	_front = _section("FrontAndRoof",parts.FrontAndRoof)
	_east = _section("East",parts.East)
	_west = _section("West",parts.West)
	_hinge.name = "Hinge"
	_hinge.position = HINGE
	add_child(_hinge)
	var door := _section("OakDoor",parts.OakDoor,_hinge)
	door.position = -HINGE
	_room.name = "Farmhouse"
	_room.visible = false
	add_child(_room)
	_section("BoardsAndSills",parts.BoardsAndSills,_room)
	# Same mesh cache and relative layout as world/rooms.gd. The field
	# footprint is three tiles across, the room itself spans fifteen.
	var hearth := _furnish("hearth",Vector2i(0,-4),Vector2(0,-.92),.59)
	var light := hearth.get_node("Hearthlight") as OmniLight3D
	light.omni_range = 2.15
	light.light_energy = 1.76
	_furnish("bed",Vector2i(-5,-3),Vector2(-.87,-.45),.53)
	_furnish("table",Vector2i(2,0),Vector2(.69,.19),.63)
	_furnish("stove",Vector2i(4,-3),Vector2(.87,-.93),.48)

func _section(label: String, surface: ArrayMesh, parent: Node3D = self) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = surface
	parent.add_child(part)
	return part

func _furnish(kind: String, grid: Vector2i, point: Vector2, factor: float) -> Node3D:
	var part := Props.make({"art":kind,"p":grid,"reduced":true},"home")
	part.position = Vector3(point.x,.408,point.y)
	part.scale = Vector3.ONE*factor
	_room.add_child(part)
	return part

func approach(offset: Vector2, down: Vector2, dt: float, quiet: bool) -> float:
	# The arc begins before the threshold. When the door is nearly open
	# remove the roof and the wall facing the lens, leaving the far wall.
	var target := 1.0-smoothstep(.65,1.4,offset.distance_to(STEP))
	var amount := target if quiet or dt<=0.0 else move_toward(_open,target,dt*3.2)
	if amount==0.0 and _open==0.0: return 0.0
	_open = amount
	_hinge.rotation.y = 1.74*smoothstep(0.0,1.0,amount)
	_room.visible = amount>0.0
	# Separate thresholds prevent flickering at the edge of a step.
	_revealed = amount>(.42 if _revealed else .62)
	_front.visible = not _revealed
	_east.visible = not _revealed or down.x<-.12
	_west.visible = not _revealed or down.x>.12
	return amount
