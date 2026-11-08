class_name SkeletonRagdoll
extends Node3D
## The same RagdollSpec built the Godot way: a Skeleton3D with a PhysicalBoneSimulator3D and one PhysicalBone3D per
## physical bone. Exists to measure that route against RagdollRig (docs/RAGDOLL_SPIKE.md); it has no pool, freeze or
## gravity support.

var spec: RagdollSpec
var config: RagdollConfig
var skeleton: Skeleton3D
var simulator: PhysicalBoneSimulator3D
var bones: Array[PhysicalBone3D] = []
var joint_total: int = 0


static func create(p_spec: RagdollSpec, p_config: RagdollConfig) -> SkeletonRagdoll:
	var ragdoll := SkeletonRagdoll.new()
	ragdoll.spec = p_spec
	ragdoll.config = p_config
	ragdoll.top_level = true
	ragdoll._build()
	return ragdoll


func body_count() -> int:
	return bones.size()


func activate(parent: Node, at: Transform3D, impulse: Vector3 = Vector3.ZERO) -> void:
	transform = at
	parent.add_child(self)
	simulator.physical_bones_start_simulation()
	if impulse != Vector3.ZERO and not bones.is_empty():
		bones[mini(1, bones.size() - 1)].apply_central_impulse(impulse)


func _build() -> void:
	skeleton = Skeleton3D.new()
	add_child(skeleton)
	var physical := spec.physical_bones()
	var index_by_name: Dictionary = {}
	var joint_by_name: Dictionary = {}
	for bone in physical:
		var index := skeleton.get_bone_count()
		skeleton.add_bone(bone.bone_name)
		index_by_name[bone.bone_name] = index
		joint_by_name[bone.bone_name] = bone.joint_position
		var parent_origin := Vector3.ZERO
		if index_by_name.has(bone.parent):
			skeleton.set_bone_parent(index, index_by_name[bone.parent])
			parent_origin = joint_by_name[bone.parent]
		skeleton.set_bone_rest(index, Transform3D(Basis.IDENTITY, bone.joint_position - parent_origin))
		skeleton.set_bone_pose(index, Transform3D.IDENTITY)
	simulator = PhysicalBoneSimulator3D.new()
	skeleton.add_child(simulator)
	for bone in physical:
		_add_physical_bone(bone)


func _add_physical_bone(bone: RagdollBoneSpec) -> void:
	var physical := PhysicalBone3D.new()
	physical.name = "Physical_" + bone.bone_name
	physical.bone_name = bone.bone_name
	simulator.add_child(physical)
	var body_offset := Transform3D(bone.shape_basis(), bone.shape_center)
	physical.body_offset = body_offset
	physical.mass = spec.bone_mass(bone)
	physical.linear_damp = config.linear_damp
	physical.angular_damp = config.angular_damp
	physical.linear_damp_mode = PhysicalBone3D.DAMP_MODE_REPLACE
	physical.angular_damp_mode = PhysicalBone3D.DAMP_MODE_REPLACE
	physical.can_sleep = config.can_sleep
	physical.friction = config.friction
	physical.bounce = config.bounce
	physical.collision_layer = config.body_layer()
	physical.collision_mask = config.body_mask()
	var shape_node := CollisionShape3D.new()
	shape_node.shape = spec.shape_for(bone)
	physical.add_child(shape_node)
	var mesh := MeshInstance3D.new()
	mesh.mesh = spec.mesh_for(bone)
	mesh.material_override = spec.material()
	physical.add_child(mesh)
	_configure_joint(physical, bone, body_offset)
	bones.append(physical)


func _configure_joint(physical: PhysicalBone3D, bone: RagdollBoneSpec, body_offset: Transform3D) -> void:
	if bone.parent == &"" or bone.joint_kind == RagdollBoneSpec.JointKind.NONE:
		physical.joint_type = PhysicalBone3D.JOINT_TYPE_NONE
		return
	joint_total += 1
	var frame := Basis.IDENTITY
	match bone.joint_kind:
		RagdollBoneSpec.JointKind.HINGE:
			physical.joint_type = PhysicalBone3D.JOINT_TYPE_HINGE
			frame = RagdollBoneSpec.basis_aligning(Vector3.BACK, bone.hinge_axis.normalized())
			physical.set("joint_constraints/angular_limit_enabled", true)
			physical.set("joint_constraints/angular_limit_lower", bone.hinge_min_degrees)
			physical.set("joint_constraints/angular_limit_upper", bone.hinge_max_degrees)
		RagdollBoneSpec.JointKind.PIN:
			physical.joint_type = PhysicalBone3D.JOINT_TYPE_PIN
		_:
			physical.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
			frame = RagdollBoneSpec.basis_aligning(Vector3.RIGHT, bone.limb_direction())
			physical.set("joint_constraints/swing_span", bone.swing_degrees)
			physical.set("joint_constraints/twist_span", bone.twist_degrees)
	physical.joint_offset = Transform3D(body_offset.basis.inverse() * frame, -(body_offset.basis.inverse() * body_offset.origin))
