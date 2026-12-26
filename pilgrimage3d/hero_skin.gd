extends Skeleton3D
## Work in the spine frame so the head, cloak and action sockets keep their
## own local transforms. The shirt, sleeves and legs share a single draw.
const G = preload("res://pilgrimage3d/hero_mesh.gd")
const Contours = preload("res://pilgrimage3d/hero_contours.gd")
var _spine: Node3D
var _skin := Skin.new()
var _limbs: Array[Chain] = []
var _chest: int
var _pelvis: int
var _cut: Transform3D

class Chain:
	var arm: bool
	var upper: Node3D
	var lower: Node3D
	var tip: Node3D
	var origin: Vector3
	var elbow: float
	var wrist: float
	var socket: int
	var proximal: int
	var distal: int
	var hinge: int
	var muscle: int
	var end: int

func _bone(label: String, parent: int, rest: Transform3D) -> int:
	var id := add_bone(label)
	if parent>=0:
		set_bone_parent(id,parent)
	set_bone_rest(id,rest)
	set_bone_pose(id,rest)
	_skin.add_bind(id,get_bone_global_rest(id).affine_inverse())
	return id

func _chain(upper: Node3D, lower: Node3D, tip: Node3D, arm: bool) -> Chain:
	var link := Chain.new()
	link.arm = arm
	link.upper = upper
	link.lower = lower
	link.tip = tip
	link.origin = upper.position
	link.elbow = lower.position.y
	link.wrist = tip.position.y
	link.socket = _chest if arm else _pelvis
	link.proximal = _bone(upper.name,link.socket,upper.transform)
	link.distal = _bone(lower.name,link.proximal,lower.transform)
	link.end = _bone(tip.name,link.distal,tip.transform)
	link.hinge = _bone(str(lower.name)+"Fold",link.proximal,lower.transform)
	link.muscle = _bone(str(upper.name)+"Flex",link.proximal,Transform3D.IDENTITY)
	_limbs.append(link)
	return link

func fit(actor: Node3D) -> void:
	_spine = actor._body
	_chest = _bone("Chest",-1,Transform3D.IDENTITY)
	_pelvis = _bone("Pelvis",_chest,Transform3D.IDENTITY)
	for i in 2:
		_chain(actor._shoulders[i],actor._elbows[i],actor._hands[i],true)
		_chain(actor._thighs[i],actor._knees[i],actor._feet[i],false)
	var coat := _spine.get_node("Tunic") as MeshInstance3D
	_cut = coat.transform
	redress(actor,coat.mesh)
	coat.transform = Transform3D.IDENTITY
	coat.skin = _skin
	coat.skeleton = coat.get_path_to(self)
	# The actor can be curled on the ground or fully extended in a dive.
	coat.custom_aabb = AABB(Vector3(-1,-1.15,-1),Vector3(2,2.3,2))
	# Sample after gait, mounting, meals, work and duel overrides.
	process_priority = 100

# Preserve the bind pose even while an equip action arrives mid-stride.
func redress(actor: Node3D, cut: Mesh) -> void:
	var coat := _spine.get_node("Tunic") as MeshInstance3D
	var surface := Contours.new()
	surface.shirt(cut,_cut,_chest,_pelvis,_limbs,actor._geo.sleepwear)
	for link in _limbs:
		surface.limb(actor._geo,actor._appearance,actor._detailed,link)
	coat.mesh = surface.finish()

func _process(_delta: float) -> void:
	if is_visible_in_tree():
		sync_pose()

func sync_pose() -> void:
	set_bone_pose(_pelvis,_spine.transform.affine_inverse())
	for link in _limbs:
		var lower := link.lower.transform
		set_bone_pose(link.proximal,link.upper.transform)
		set_bone_pose(link.distal,lower)
		set_bone_pose(link.end,link.tip.transform)
		# A halfway frame preserves the silhouette at a folded elbow or
		# knee. Blending the two end rotations alone would flatten it.
		var rotation := lower.basis.get_rotation_quaternion()
		var flex := smoothstep(0.1,1.95,absf(rotation.get_angle()))
		var middle := Basis(Quaternion.IDENTITY.slerp(rotation,0.5))
		var radius := Vector3(1.0+0.06*flex,1.0,1.0-0.09*flex)
		set_bone_pose(link.hinge,Transform3D(middle.scaled_local(radius),lower.origin))
		# Pull the biceps up and out on flexion. The quadriceps thicken
		# more subtly as a loaded leg enters a crouch.
		var load := flex*(1.0 if link.arm else 0.53)
		var stretch := Vector3(1.0+0.081*load,1.0,1.0+0.123*load)
		var lift := Vector3(0,0.011*load,0.009*load)
		set_bone_pose(link.muscle,Transform3D(Basis.from_scale(stretch),lift))
