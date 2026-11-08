class_name RagdollSpec
extends Resource
## A ragdoll as data: bones (parents first), a height and a total mass. `humanoid(bone_count)` builds the reduced
## rigs the spike compares: 1, 3, 6, 11, 15 and 22 bones. Limbs that a reduced rig has no body for are follower
## meshes (`physical = false`).

const REFERENCE_HEIGHT := 1.75
const MIN_BODY_MASS := 0.04

const BOX := RagdollBoneSpec.ShapeKind.BOX
const CAPSULE := RagdollBoneSpec.ShapeKind.CAPSULE
const SPHERE := RagdollBoneSpec.ShapeKind.SPHERE
const NO_JOINT := RagdollBoneSpec.JointKind.NONE
const CONE := RagdollBoneSpec.JointKind.CONE_TWIST

@export var bones: Array[RagdollBoneSpec] = []
@export var height: float = 1.2
@export var total_mass: float = 5.0
@export var color: Color = Color(0.85, 0.6, 0.35)

var _shape_cache: Dictionary = {}
var _mesh_cache: Dictionary = {}
var _material: StandardMaterial3D


func physical_bones() -> Array[RagdollBoneSpec]:
	var result: Array[RagdollBoneSpec] = []
	for bone in bones:
		if bone.physical:
			result.append(bone)
	return result


func bone_mass(bone: RagdollBoneSpec) -> float:
	var fractions := 0.0
	for other in bones:
		if other.physical:
			fractions += other.mass_fraction
	return maxf(total_mass * bone.mass_fraction / maxf(fractions, 0.001), MIN_BODY_MASS)


func shape_for(bone: RagdollBoneSpec) -> Shape3D:
	var shape: Shape3D = _shape_cache.get(bone.bone_name)
	if shape == null:
		shape = _make_shape(bone)
		_shape_cache[bone.bone_name] = shape
	return shape


func mesh_for(bone: RagdollBoneSpec) -> Mesh:
	var mesh: Mesh = _mesh_cache.get(bone.bone_name)
	if mesh == null:
		mesh = _make_mesh(bone)
		_mesh_cache[bone.bone_name] = mesh
	return mesh


func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.albedo_color = color
	return _material


func _make_shape(bone: RagdollBoneSpec) -> Shape3D:
	match bone.shape_kind:
		CAPSULE:
			var capsule := CapsuleShape3D.new()
			capsule.radius = bone.shape_size.x
			capsule.height = bone.shape_size.y + 2.0 * bone.shape_size.x
			return capsule
		SPHERE:
			var sphere := SphereShape3D.new()
			sphere.radius = bone.shape_size.x
			return sphere
	var box := BoxShape3D.new()
	box.size = bone.shape_size
	return box


func _make_mesh(bone: RagdollBoneSpec) -> Mesh:
	match bone.shape_kind:
		CAPSULE:
			var capsule := CapsuleMesh.new()
			capsule.radius = bone.shape_size.x
			capsule.height = bone.shape_size.y + 2.0 * bone.shape_size.x
			capsule.radial_segments = 8
			capsule.rings = 2
			return capsule
		SPHERE:
			var sphere := SphereMesh.new()
			sphere.radius = bone.shape_size.x
			sphere.height = bone.shape_size.x * 2.0
			sphere.radial_segments = 8
			sphere.rings = 4
			return sphere
	var box := BoxMesh.new()
	box.size = bone.shape_size
	return box


## `bone_count` is 1, 3, 6, 11, 15 or 22. Sizes are written for a REFERENCE_HEIGHT human, then scaled to `height`.
static func humanoid(bone_count: int, height: float = 1.2, total_mass: float = 5.0) -> RagdollSpec:
	var spec := RagdollSpec.new()
	spec.height = height
	spec.total_mass = total_mass
	var scale := height / REFERENCE_HEIGHT
	var table := _humanoid_table(bone_count)
	for bone in table:
		_scale_bone(bone, scale)
	spec.bones = table
	return spec


static func _scale_bone(bone: RagdollBoneSpec, scale: float) -> void:
	bone.joint_position *= scale
	bone.shape_center *= scale
	if bone.shape_kind == BOX:
		bone.shape_size *= scale
	else:
		bone.shape_size = Vector3(bone.shape_size.x, bone.shape_size.y, 0.0) * scale


static func _humanoid_table(bone_count: int) -> Array[RagdollBoneSpec]:
	match bone_count:
		1:
			return _table_1()
		3:
			return _table_3()
		6:
			return _table_6()
		11:
			return _table_11()
		15:
			return _table_15()
	return _table_22()


static func _bone(
	bone_name: String, parent: String, joint: Vector3, kind: RagdollBoneSpec.ShapeKind, size: Vector3,
	center: Vector3, mass: float, joint_kind: RagdollBoneSpec.JointKind = CONE, swing: float = 45.0,
	twist: float = 30.0, axis: Vector3 = Vector3.DOWN, physical: bool = true,
) -> RagdollBoneSpec:
	var bone := RagdollBoneSpec.new()
	bone.bone_name = StringName(bone_name)
	bone.parent = StringName(parent)
	bone.joint_position = joint
	bone.shape_kind = kind
	bone.shape_size = size
	bone.shape_center = center
	bone.shape_axis = axis
	bone.mass_fraction = mass
	bone.joint_kind = joint_kind
	bone.swing_degrees = swing
	bone.twist_degrees = twist
	bone.physical = physical
	return bone


static func _hinge(bone: RagdollBoneSpec, low: float, high: float) -> RagdollBoneSpec:
	bone.joint_kind = RagdollBoneSpec.JointKind.HINGE
	bone.hinge_axis = Vector3.RIGHT
	bone.hinge_min_degrees = low
	bone.hinge_max_degrees = high
	return bone


static func _both_sides(table: Array[RagdollBoneSpec], make: Callable) -> void:
	for side in [1.0, -1.0]:
		var suffix := "_l" if side > 0.0 else "_r"
		for bone: RagdollBoneSpec in make.call(side, suffix):
			table.append(bone)


static func _torso_15() -> Array[RagdollBoneSpec]:
	return [
		_bone("pelvis", "", Vector3(0, 1.0, 0), BOX, Vector3(0.30, 0.18, 0.18), Vector3.ZERO, 0.14, NO_JOINT),
		_bone("chest", "pelvis", Vector3(0, 1.09, 0), BOX, Vector3(0.34, 0.46, 0.20), Vector3(0, 0.23, 0), 0.32, CONE, 30.0, 25.0),
		_bone("head", "chest", Vector3(0, 1.55, 0), SPHERE, Vector3(0.11, 0, 0), Vector3(0, 0.19, 0), 0.08, CONE, 40.0, 40.0),
	]


static func _table_15() -> Array[RagdollBoneSpec]:
	var table := _torso_15()
	_both_sides(table, _arm_chain_15)
	_both_sides(table, _leg_chain_15)
	return table


static func _arm_chain_15(side: float, suffix: String) -> Array[RagdollBoneSpec]:
	var upper := "upperarm" + suffix
	var lower := "forearm" + suffix
	return [
		_bone(upper, "chest", Vector3(0.20 * side, 1.50, 0), CAPSULE, Vector3(0.045, 0.22, 0), Vector3(0, -0.13, 0), 0.027, CONE, 90.0, 45.0),
		_hinge(_bone(lower, upper, Vector3(0.20 * side, 1.24, 0), CAPSULE, Vector3(0.04, 0.20, 0), Vector3(0, -0.12, 0), 0.016), 0.0, 140.0),
		_bone("hand" + suffix, lower, Vector3(0.20 * side, 1.02, 0), SPHERE, Vector3(0.045, 0, 0), Vector3(0, -0.05, 0), 0.006, CONE, 60.0, 30.0),
	]


static func _leg_chain_15(side: float, suffix: String) -> Array[RagdollBoneSpec]:
	var thigh := "thigh" + suffix
	var shin := "shin" + suffix
	return [
		_bone(thigh, "pelvis", Vector3(0.09 * side, 0.96, 0), CAPSULE, Vector3(0.07, 0.34, 0), Vector3(0, -0.2, 0), 0.10, CONE, 70.0, 30.0),
		_hinge(_bone(shin, thigh, Vector3(0.09 * side, 0.54, 0), CAPSULE, Vector3(0.055, 0.30, 0), Vector3(0, -0.17, 0), 0.0465), -140.0, 0.0),
		_bone("foot" + suffix, shin, Vector3(0.09 * side, 0.10, 0), BOX, Vector3(0.09, 0.07, 0.25), Vector3(0, -0.035, -0.05), 0.0145, CONE, 30.0, 20.0),
	]


static func _table_11() -> Array[RagdollBoneSpec]:
	var table := _torso_15()
	_both_sides(table, _arm_chain_11)
	_both_sides(table, _leg_chain_11)
	return table


static func _arm_chain_11(side: float, suffix: String) -> Array[RagdollBoneSpec]:
	var upper := "upperarm" + suffix
	return [
		_bone(upper, "chest", Vector3(0.20 * side, 1.50, 0), CAPSULE, Vector3(0.045, 0.22, 0), Vector3(0, -0.13, 0), 0.027, CONE, 90.0, 45.0),
		_hinge(_bone("forearm" + suffix, upper, Vector3(0.20 * side, 1.24, 0), CAPSULE, Vector3(0.04, 0.26, 0), Vector3(0, -0.15, 0), 0.022), 0.0, 140.0),
	]


static func _leg_chain_11(side: float, suffix: String) -> Array[RagdollBoneSpec]:
	var thigh := "thigh" + suffix
	return [
		_bone(thigh, "pelvis", Vector3(0.09 * side, 0.96, 0), CAPSULE, Vector3(0.07, 0.34, 0), Vector3(0, -0.2, 0), 0.10, CONE, 70.0, 30.0),
		_hinge(_bone("shin" + suffix, thigh, Vector3(0.09 * side, 0.54, 0), CAPSULE, Vector3(0.055, 0.38, 0), Vector3(0, -0.22, 0), 0.0605), -140.0, 0.0),
	]


static func _table_6() -> Array[RagdollBoneSpec]:
	var table: Array[RagdollBoneSpec] = [
		_bone("torso", "", Vector3(0, 1.0, 0), BOX, Vector3(0.34, 0.55, 0.20), Vector3(0, 0.28, 0), 0.46, NO_JOINT),
		_bone("head", "torso", Vector3(0, 1.55, 0), SPHERE, Vector3(0.11, 0, 0), Vector3(0, 0.19, 0), 0.08, CONE, 40.0, 40.0),
	]
	_both_sides(table, _arm_6)
	_both_sides(table, _leg_6)
	return table


static func _arm_6(side: float, suffix: String) -> Array[RagdollBoneSpec]:
	return [_bone("arm" + suffix, "torso", Vector3(0.20 * side, 1.50, 0), CAPSULE, Vector3(0.042, 0.46, 0), Vector3(0, -0.26, 0), 0.05, CONE, 90.0, 45.0)]


static func _leg_6(side: float, suffix: String) -> Array[RagdollBoneSpec]:
	return [_bone("leg" + suffix, "torso", Vector3(0.09 * side, 0.96, 0), CAPSULE, Vector3(0.06, 0.74, 0), Vector3(0, -0.43, 0), 0.16, CONE, 60.0, 30.0)]


static func _table_3() -> Array[RagdollBoneSpec]:
	var table: Array[RagdollBoneSpec] = [
		_bone("pelvis", "", Vector3(0, 1.0, 0), BOX, Vector3(0.30, 0.18, 0.18), Vector3.ZERO, 0.20, NO_JOINT),
		_bone("chest", "pelvis", Vector3(0, 1.09, 0), BOX, Vector3(0.34, 0.46, 0.20), Vector3(0, 0.23, 0), 0.32, CONE, 30.0, 25.0),
		_bone("head", "chest", Vector3(0, 1.55, 0), SPHERE, Vector3(0.11, 0, 0), Vector3(0, 0.19, 0), 0.08, CONE, 40.0, 40.0),
	]
	_both_sides(table, _follower_arm_on_chest)
	_both_sides(table, _follower_leg_on_pelvis)
	return table


static func _follower_arm_on_chest(side: float, suffix: String) -> Array[RagdollBoneSpec]:
	return [_follower("arm" + suffix, "chest", Vector3(0.20 * side, 1.50, 0), Vector3(0.042, 0.46, 0), Vector3(0, -0.26, 0))]


static func _follower_leg_on_pelvis(side: float, suffix: String) -> Array[RagdollBoneSpec]:
	return [_follower("leg" + suffix, "pelvis", Vector3(0.09 * side, 0.96, 0), Vector3(0.06, 0.74, 0), Vector3(0, -0.43, 0))]


static func _follower(bone_name: String, parent: String, joint: Vector3, size: Vector3, center: Vector3) -> RagdollBoneSpec:
	return _bone(bone_name, parent, joint, CAPSULE, size, center, 0.0, NO_JOINT, 0.0, 0.0, Vector3.DOWN, false)


static func _table_1() -> Array[RagdollBoneSpec]:
	var table: Array[RagdollBoneSpec] = [
		_bone("body", "", Vector3(0, 0.95, 0), CAPSULE, Vector3(0.18, 0.80, 0), Vector3(0, 0.1, 0), 1.0, NO_JOINT, 0.0, 0.0, Vector3.UP),
		_bone("head", "body", Vector3(0, 1.55, 0), SPHERE, Vector3(0.11, 0, 0), Vector3(0, 0.19, 0), 0.0, NO_JOINT, 0.0, 0.0, Vector3.DOWN, false),
	]
	_both_sides(table, _follower_arm_on_body)
	_both_sides(table, _follower_leg_on_body)
	return table


static func _follower_arm_on_body(side: float, suffix: String) -> Array[RagdollBoneSpec]:
	return [_follower("arm" + suffix, "body", Vector3(0.20 * side, 1.50, 0), Vector3(0.042, 0.46, 0), Vector3(0, -0.26, 0))]


static func _follower_leg_on_body(side: float, suffix: String) -> Array[RagdollBoneSpec]:
	return [_follower("leg" + suffix, "body", Vector3(0.09 * side, 0.96, 0), Vector3(0.06, 0.74, 0), Vector3(0, -0.43, 0))]


static func _table_22() -> Array[RagdollBoneSpec]:
	var table: Array[RagdollBoneSpec] = [
		_bone("pelvis", "", Vector3(0, 1.0, 0), BOX, Vector3(0.30, 0.18, 0.18), Vector3.ZERO, 0.14, NO_JOINT),
		_bone("spine_01", "pelvis", Vector3(0, 1.09, 0), BOX, Vector3(0.28, 0.10, 0.17), Vector3(0, 0.05, 0), 0.06, CONE, 20.0, 20.0),
		_bone("spine_02", "spine_01", Vector3(0, 1.19, 0), BOX, Vector3(0.30, 0.12, 0.18), Vector3(0, 0.06, 0), 0.08, CONE, 20.0, 20.0),
		_bone("chest", "spine_02", Vector3(0, 1.31, 0), BOX, Vector3(0.34, 0.22, 0.20), Vector3(0, 0.12, 0), 0.18, CONE, 25.0, 20.0),
		_bone("neck", "chest", Vector3(0, 1.55, 0), CAPSULE, Vector3(0.045, 0.06, 0), Vector3(0, 0.04, 0), 0.01, CONE, 40.0, 40.0, Vector3.UP),
		_bone("head", "neck", Vector3(0, 1.63, 0), SPHERE, Vector3(0.11, 0, 0), Vector3(0, 0.11, 0), 0.07, CONE, 40.0, 40.0),
	]
	_both_sides(table, _limbs_22)
	return table


static func _limbs_22(side: float, suffix: String) -> Array[RagdollBoneSpec]:
	var clavicle := "clavicle" + suffix
	var upper := "upperarm" + suffix
	var lower := "forearm" + suffix
	var thigh := "thigh" + suffix
	var shin := "shin" + suffix
	var foot := "foot" + suffix
	return [
		_bone(clavicle, "chest", Vector3(0.04 * side, 1.50, 0), CAPSULE, Vector3(0.04, 0.10, 0), Vector3(0.07 * side, 0, 0), 0.01, CONE, 15.0, 10.0, Vector3.RIGHT * side),
		_bone(upper, clavicle, Vector3(0.20 * side, 1.50, 0), CAPSULE, Vector3(0.045, 0.22, 0), Vector3(0, -0.13, 0), 0.027, CONE, 90.0, 45.0),
		_hinge(_bone(lower, upper, Vector3(0.20 * side, 1.24, 0), CAPSULE, Vector3(0.04, 0.20, 0), Vector3(0, -0.12, 0), 0.016), 0.0, 140.0),
		_bone("hand" + suffix, lower, Vector3(0.20 * side, 1.02, 0), SPHERE, Vector3(0.045, 0, 0), Vector3(0, -0.05, 0), 0.006, CONE, 60.0, 30.0),
		_bone(thigh, "pelvis", Vector3(0.09 * side, 0.96, 0), CAPSULE, Vector3(0.07, 0.34, 0), Vector3(0, -0.2, 0), 0.10, CONE, 70.0, 30.0),
		_hinge(_bone(shin, thigh, Vector3(0.09 * side, 0.54, 0), CAPSULE, Vector3(0.055, 0.30, 0), Vector3(0, -0.17, 0), 0.0465), -140.0, 0.0),
		_bone(foot, shin, Vector3(0.09 * side, 0.10, 0), BOX, Vector3(0.09, 0.07, 0.16), Vector3(0, -0.035, -0.03), 0.0145, CONE, 30.0, 20.0),
		_hinge(_bone("toe" + suffix, foot, Vector3(0.09 * side, 0.03, -0.12), BOX, Vector3(0.08, 0.04, 0.08), Vector3(0, -0.015, -0.03), 0.004), -30.0, 30.0),
	]
