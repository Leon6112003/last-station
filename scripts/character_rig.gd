class_name CharacterRig
extends RefCounted
## Optional 3D astronaut model for the third-person view ("Astronaut" by Teh_Bucket, CC0, see
## LICENSES.md). The game works without it: if the file is missing, `create` returns null and the
## player keeps the astronaut built from simple shapes.
##
## The model is posed from code, not from its own animation: the arms are lowered from the model's
## T-pose, then the upper arms and legs swing by the same angles the shape avatar uses (walking,
## standing and swimming all come from PlayerController._update_bob).

const PATH := "res://assets/characters/astronaut.glb"
const ARM_DROP := 1.18         # radians the arms are lowered from the T-pose (about 68 degrees)
const ELBOW_BEND := 0.25       # radians: a slight bend so the arms do not look stiff
## The rig's arm bones start in the middle of the chest, so turning them there would push the arms
## into the body. They are turned about the real shoulder instead: this far along the upper arm bone.
const SHOULDER_ALONG_BONE := 0.26
const ARM_BONES: Array[String] = ["arm1.L", "arm1.R"]
const FOREARM_BONES: Array[String] = ["arm2.L", "arm2.R"]
const LEG_BONES: Array[String] = ["leg.L", "leg.R"]

var model: Node3D
var _skeleton: Skeleton3D
var _arms: Array[int] = []      # upper arm bones, the one on the -x side first (like the shape avatar)
var _forearms: Array[int] = []
var _legs: Array[int] = []
var _arm_side: Array[float] = []   # -1 or +1: which way the arm points in the T-pose


static func available() -> bool:
	return ResourceLoader.exists(PATH)


## Loads the model into `parent`, standing on parent's origin, facing -Z, `height` metres tall.
## Returns null if the file is missing or is not the expected rig.
static func create(parent: Node3D, height: float) -> CharacterRig:
	if not available():
		return null
	var scene := load(PATH) as PackedScene
	if scene == null:
		return null
	var instance := scene.instantiate() as Node3D
	if instance == null:
		return null
	var rig := CharacterRig.new()
	if not rig._setup(instance, height):
		instance.free()
		return null
	parent.add_child(instance)
	return rig


func _setup(instance: Node3D, height: float) -> bool:
	_skeleton = instance.find_child("Skeleton3D", true, false) as Skeleton3D
	if _skeleton == null:
		return false
	var player := instance.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player != null:
		player.stop()   # posed from code (the model's own "run" clip is a jumping-jack)
	_arms = _sorted_bones(ARM_BONES)
	_forearms = _sorted_bones(FOREARM_BONES)
	_legs = _sorted_bones(LEG_BONES)
	if _arms.size() != 2 or _legs.size() != 2:
		return false
	for bone in _arms:
		_arm_side.append(signf(_tail(bone).x - _skeleton.get_bone_global_rest(bone).origin.x))

	# Scale to the wanted height and stand the feet on the origin.
	var bounds := _mesh_bounds(instance)
	if bounds.size.y <= 0.0:
		return false
	var factor := height / bounds.size.y
	instance.scale = Vector3.ONE * factor
	instance.position.y = -bounds.position.y * factor
	model = instance
	pose([0.0, 0.0], [0.0, 0.0])
	return true


## Sets the swing of each upper arm and leg (radians about the body's left-right axis, the same
## convention as the shape avatar's pivots: positive swings the limb forward and down from the front).
## `arm_spread` and `leg_spread` (radians) lift the arms and legs out to the sides, for floating.
func pose(arm_angles: Array, leg_angles: Array, arm_spread: float = 0.0, leg_spread: float = 0.0) -> void:
	for i in _arms.size():
		var side := _arm_side[i]
		var lowered := Basis(Vector3.RIGHT, float(arm_angles[i])) * Basis(Vector3.BACK, -side * (ARM_DROP - arm_spread))
		_set_global_rotation(_arms[i], lowered, SHOULDER_ALONG_BONE)
	for i in _forearms.size():
		# Bend the elbow forward a little (in the upper arm's own space it is a turn about its up axis).
		_skeleton.set_bone_pose_rotation(_forearms[i], _skeleton.get_bone_rest(_forearms[i]).basis.get_rotation_quaternion() * Quaternion(Vector3.UP, -_arm_side[i] * ELBOW_BEND))
	for i in _legs.size():
		var leg_side := -1.0 if i == 0 else 1.0   # _legs is ordered -x side first
		_set_global_rotation(_legs[i], Basis(Vector3.RIGHT, float(leg_angles[i])) * Basis(Vector3.BACK, leg_side * leg_spread))


## Turns `bone` by `turn` (in skeleton space), assuming its parent is at rest. The turn is about a
## point `pivot_along` metres along the bone from its head (0 = about the head itself).
func _set_global_rotation(bone: int, turn: Basis, pivot_along: float = 0.0) -> void:
	var parent := _skeleton.get_bone_parent(bone)
	var parent_rest := _skeleton.get_bone_global_rest(parent) if parent >= 0 else Transform3D.IDENTITY
	var rest := _skeleton.get_bone_global_rest(bone)
	var pivot := rest.origin + (_tail(bone) - rest.origin).normalized() * pivot_along
	var wanted := Transform3D(turn * rest.basis, pivot + turn * (rest.origin - pivot))
	var local := parent_rest.affine_inverse() * wanted
	_skeleton.set_bone_pose_rotation(bone, local.basis.get_rotation_quaternion())
	_skeleton.set_bone_pose_position(bone, local.origin)


## The bones with these names, ordered by their position: the one on the -x side first.
func _sorted_bones(names: Array[String]) -> Array[int]:
	var found: Array[int] = []
	for bone_name in names:
		var index := _skeleton.find_bone(bone_name)
		if index < 0:
			index = _skeleton.find_bone(bone_name.replace(".", "_"))
		if index >= 0:
			found.append(index)
	found.sort_custom(func(a: int, b: int) -> bool: return _tail(a).x < _tail(b).x)
	return found


## Where a bone ends (its first child's head), in skeleton space.
func _tail(bone: int) -> Vector3:
	var children := _skeleton.get_bone_children(bone)
	if children.size() > 0:
		return _skeleton.get_bone_global_rest(children[0]).origin
	return _skeleton.get_bone_global_rest(bone).origin + _skeleton.get_bone_global_rest(bone).basis.y * 0.3


## Bounding box of every mesh under `root`, in root's own space, before any scaling.
static func _mesh_bounds(root: Node3D) -> AABB:
	var merged := AABB()
	var first := true
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		var transform := Transform3D.IDENTITY
		var walker: Node = mesh_node
		while walker != root and walker is Node3D:
			transform = (walker as Node3D).transform * transform
			walker = walker.get_parent()
		var box := transform * mesh_node.get_aabb()
		merged = box if first else merged.merge(box)
		first = false
	return merged
