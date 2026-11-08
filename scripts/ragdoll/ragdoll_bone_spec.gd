class_name RagdollBoneSpec
extends Resource
## One bone of a ragdoll rig, in doll space at rest (standing, facing -Z, feet at y = 0). The body's origin sits at
## `joint_position`, which is also the pivot of the joint to `parent`. A bone with `physical = false` has no body: it
## is a mesh that hangs off `parent` and swings procedurally.

enum ShapeKind { BOX, CAPSULE, SPHERE }
enum JointKind { NONE, PIN, CONE_TWIST, HINGE, SIX_DOF }

@export var bone_name: StringName
@export var parent: StringName
@export var physical: bool = true
@export var joint_position: Vector3
@export var shape_kind: ShapeKind = ShapeKind.BOX
## BOX: full size. CAPSULE: x = radius, y = distance between the cap centres. SPHERE: x = radius.
@export var shape_size: Vector3 = Vector3.ONE * 0.1
@export var shape_center: Vector3
## CAPSULE only: the direction of its long axis.
@export var shape_axis: Vector3 = Vector3.DOWN
@export var mass_fraction: float = 0.01
@export var joint_kind: JointKind = JointKind.CONE_TWIST
@export var swing_degrees: float = 45.0
@export var twist_degrees: float = 30.0
## HINGE only: rotation axis (doll space) and range in degrees.
@export var hinge_axis: Vector3 = Vector3.RIGHT
@export var hinge_min_degrees: float = 0.0
@export var hinge_max_degrees: float = 0.0


func shape_basis() -> Basis:
	if shape_kind != ShapeKind.CAPSULE:
		return Basis.IDENTITY
	return RagdollBoneSpec.basis_aligning(Vector3.UP, shape_axis.normalized())


## Direction of the joint's own X axis for cone-twist joints (twist runs along the limb).
func limb_direction() -> Vector3:
	return shape_axis.normalized() if shape_kind == ShapeKind.CAPSULE else Vector3.DOWN


static func basis_aligning(from: Vector3, to: Vector3) -> Basis:
	var alignment := from.dot(to)
	if alignment > 0.9999:
		return Basis.IDENTITY
	if alignment < -0.9999:
		var helper := Vector3.FORWARD if absf(from.y) > 0.9 else Vector3.UP
		return Basis(from.cross(helper).normalized(), PI)
	return Basis(Quaternion(from, to))
