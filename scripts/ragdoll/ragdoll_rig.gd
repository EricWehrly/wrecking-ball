class_name RagdollRig
extends Node3D
## A ragdoll built from a RagdollSpec: one RigidBody3D per physical bone, a joint per child bone, shared shapes and
## meshes. A rig is built once, then cycles through the scene: `activate` places it and wakes the limbs, `freeze` turns
## it into a pose that costs the physics world little or nothing, `release` takes it out of the scene again (the pool
## keeps it for the next death).
##
## Layout: the rig is a top-level node at the spawn transform; `_physical` holds the bodies and a `_joints` node.
## Bodies keep their rest-pose transforms relative to the rig, so re-adding a parked rig needs only `reset_pose`.

enum State { PARKED, ACTIVE, FROZEN }

const FOLLOWER_SWING_PER_SPEED := 0.12
const FOLLOWER_MAX_SWING := 1.2
const DEFAULT_HIT_SHARE := 0.4

var spec: RagdollSpec
var config: RagdollConfig
var state: State = State.PARKED
var bodies: Array[RigidBody3D] = []
var joints: Array[Joint3D] = []
## Seconds since `activate`, advanced by whoever owns the rig (RagdollBudget).
var age: float = 0.0
var asleep_seconds: float = 0.0
var frozen_mode: RagdollConfig.FreezeMode = RagdollConfig.FreezeMode.KEEP_STATIC

var _physical: Node3D
var _joint_root: Node3D
var _baked: Node3D
var _body_by_name: Dictionary = {}
var _rest_by_body: Dictionary = {}
var _mesh_rest: Dictionary = {}
var _meshes: Array[MeshInstance3D] = []
var _followers: Array[MeshInstance3D] = []
var _follower_parent: Array[RigidBody3D] = []
var _follower_pivot: Array[Vector3] = []
var _follower_rest: Array[Transform3D] = []
var _mesh_owners: Array[Node] = []
var _gravity_still_ticks: int = 0
var _is_baked: bool = false


static func create(p_spec: RagdollSpec, p_config: RagdollConfig) -> RagdollRig:
	var rig := RagdollRig.new()
	rig.spec = p_spec
	rig.config = p_config
	rig.top_level = true
	rig._build()
	return rig


func body_count() -> int:
	return bodies.size()


func joint_count() -> int:
	return joints.size()


func body(bone_name: StringName) -> RigidBody3D:
	return _body_by_name.get(bone_name)


func bone_spec(bone_name: StringName) -> RagdollBoneSpec:
	for bone in spec.bones:
		if bone.bone_name == bone_name:
			return bone
	return null


## Places the rig at `at` (world transform) under `parent` with every limb awake, optionally struck by `impulse`
## (kg*m/s, applied to the chest-most body at `impulse_point`, or the root body when empty).
func activate(parent: Node, at: Transform3D, impulse: Vector3 = Vector3.ZERO, impulse_bone: StringName = &"") -> void:
	assert(state == State.PARKED, "activate needs a parked rig")
	reset_pose()
	transform = at
	parent.add_child(self)
	reset_physics_interpolation()
	state = State.ACTIVE
	age = 0.0
	asleep_seconds = 0.0
	_gravity_still_ticks = 0
	for limb in bodies:
		limb.linear_velocity = Vector3.ZERO
		limb.angular_velocity = Vector3.ZERO
		limb.sleeping = false
	if config.gravity_mode == RagdollConfig.GravityMode.BATCHED:
		RagdollGravity.instance(get_tree()).register(self)
	if impulse != Vector3.ZERO:
		apply_shot(impulse, impulse_bone)
	EventBus.emit(RagdollActivated.new(self))


## `hit_share` of the impulse goes to the struck limb (`impulse_bone`, default the chest), the rest is spread over all
## limbs by mass so they leave together. Concentrating all of it on one limb of a rig with tiny hands and feet stretches
## the joints (docs/RAGDOLL_SPIKE.md).
func apply_shot(impulse: Vector3, impulse_bone: StringName = &"", hit_share: float = DEFAULT_HIT_SHARE) -> void:
	var target: RigidBody3D = _body_by_name.get(impulse_bone)
	if target == null:
		target = _body_by_name.get(&"chest", bodies[0])
	var total_mass := 0.0
	for limb in bodies:
		total_mass += limb.mass
	var shared := impulse * (1.0 - hit_share)
	for limb in bodies:
		limb.sleeping = false
		limb.apply_central_impulse(shared * (limb.mass / total_mass))
	target.apply_central_impulse(impulse * hit_share)


## Every limb is asleep.
func is_asleep() -> bool:
	for limb in bodies:
		if not limb.sleeping:
			return false
	return true


func awake_body_count() -> int:
	var count := 0
	for limb in bodies:
		if not limb.sleeping:
			count += 1
	return count


## Turns an active rig into a pose that stays where it lay. Joints always leave the physics world.
func freeze(mode: RagdollConfig.FreezeMode) -> void:
	if state != State.ACTIVE:
		return
	_unregister_gravity()
	_physical.remove_child(_joint_root)
	frozen_mode = mode
	match mode:
		RagdollConfig.FreezeMode.KEEP_STATIC:
			_set_bodies_frozen(true, config.body_layer(), config.body_mask())
		RagdollConfig.FreezeMode.GHOST:
			_set_bodies_frozen(true, 0, 0)
		RagdollConfig.FreezeMode.BAKE:
			_bake_visuals()
	state = State.FROZEN
	EventBus.emit(RagdollFrozen.new(self, mode))


## Takes the rig out of the scene, ready for `activate` again.
func release() -> void:
	if state == State.PARKED:
		return
	_unregister_gravity()
	if get_parent() != null:
		get_parent().remove_child(self)
	if _is_baked:
		_unbake_visuals()
	_set_bodies_frozen(false, config.body_layer(), config.body_mask())
	state = State.PARKED
	EventBus.emit(RagdollReleased.new(self))


## Back to the standing rest pose with joints attached, ready to be added to the scene.
func reset_pose() -> void:
	for limb in bodies:
		limb.transform = _rest_by_body[limb]
		limb.linear_velocity = Vector3.ZERO
		limb.angular_velocity = Vector3.ZERO
	if _joint_root.get_parent() == null:
		_physical.add_child(_joint_root)
	for mesh in _meshes:
		mesh.transform = _mesh_rest[mesh]


func set_engine_gravity(use_engine: bool) -> void:
	for limb in bodies:
		limb.gravity_scale = 1.0 if use_engine else 0.0
		limb.sleeping = false
	_gravity_still_ticks = 0


## One tick of the batched gravity applier (see RagdollGravity). `check_still` is true on the ticks this rig tests
## whether it may go to sleep.
func apply_gravity(acceleration: Vector3, check_still: bool) -> void:
	var moving := false
	var any_awake := false
	for limb in bodies:
		if limb.sleeping:
			continue
		any_awake = true
		limb.apply_central_force(acceleration * limb.mass)
		if check_still and not moving:
			moving = limb.linear_velocity.length_squared() > RagdollGravity.STILL_SPEED_SQUARED \
				or limb.angular_velocity.length_squared() > RagdollGravity.STILL_SPIN_SQUARED
	if not any_awake or not check_still:
		return
	_gravity_still_ticks = 0 if moving else _gravity_still_ticks + RagdollGravity.CHECK_EVERY
	if _gravity_still_ticks >= RagdollGravity.STILL_TICKS:
		for limb in bodies:
			limb.sleeping = true


func wake_all() -> void:
	for limb in bodies:
		limb.sleeping = false
	_gravity_still_ticks = 0


func _process(_delta: float) -> void:
	if state != State.ACTIVE:
		return
	for index in _followers.size():
		_swing_follower(index)


func _swing_follower(index: int) -> void:
	var anchor := _follower_parent[index]
	if anchor.sleeping:
		return
	var rest := _follower_rest[index]
	var local_velocity := anchor.global_basis.inverse() * anchor.linear_velocity
	var swing_axis := Vector3.DOWN.cross(local_velocity)
	var swing := clampf(local_velocity.length() * FOLLOWER_SWING_PER_SPEED, 0.0, FOLLOWER_MAX_SWING)
	var around := Basis.IDENTITY
	if swing_axis.length_squared() > 0.0001:
		around = Basis(swing_axis.normalized(), swing)
	_followers[index].transform = Transform3D(around * rest.basis, _follower_pivot[index] + around * rest.origin)


func _exit_tree() -> void:
	_unregister_gravity()


func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	for detached: Node in [_physical, _joint_root, _baked]:
		if detached != null and is_instance_valid(detached) and detached.get_parent() == null:
			detached.free()


func _unregister_gravity() -> void:
	if config.gravity_mode == RagdollConfig.GravityMode.BATCHED:
		var gravity := RagdollGravity.existing()
		if gravity != null:
			gravity.unregister(self)


func _set_bodies_frozen(frozen: bool, layer: int, mask: int) -> void:
	for limb in bodies:
		limb.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		limb.freeze = frozen
		limb.collision_layer = layer
		limb.collision_mask = mask


func _bake_visuals() -> void:
	if _baked == null:
		_baked = Node3D.new()
		_baked.name = "Baked"
	add_child(_baked)
	for mesh in _meshes:
		mesh.reparent(_baked, true)
	remove_child(_physical)
	_is_baked = true


func _unbake_visuals() -> void:
	add_child(_physical)
	for index in _meshes.size():
		var mesh := _meshes[index]
		mesh.reparent(_mesh_owners[index], false)
		mesh.transform = _mesh_rest[mesh]
	remove_child(_baked)
	_is_baked = false


func _build() -> void:
	_physical = Node3D.new()
	_physical.name = "Physical"
	add_child(_physical)
	_joint_root = Node3D.new()
	_joint_root.name = "Joints"
	var material := _physics_material()
	for bone in spec.bones:
		if bone.physical:
			_add_body(bone, material)
	for bone in spec.bones:
		if bone.physical and bone.parent != &"" and _body_by_name.has(bone.parent):
			_add_joint(bone)
	for bone in spec.bones:
		if not bone.physical:
			_add_follower(bone)
	_physical.add_child(_joint_root)


func _physics_material() -> PhysicsMaterial:
	var material := PhysicsMaterial.new()
	material.friction = config.friction
	material.bounce = config.bounce
	return material


func _add_body(bone: RagdollBoneSpec, material: PhysicsMaterial) -> void:
	var limb := RigidBody3D.new()
	limb.name = bone.bone_name
	limb.mass = spec.bone_mass(bone)
	limb.physics_material_override = material
	limb.linear_damp = config.linear_damp
	limb.angular_damp = config.angular_damp
	limb.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	limb.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	limb.can_sleep = config.can_sleep
	limb.continuous_cd = config.continuous_cd
	limb.collision_layer = config.body_layer()
	limb.collision_mask = config.body_mask()
	limb.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	var shape_node := CollisionShape3D.new()
	shape_node.shape = spec.shape_for(bone)
	shape_node.transform = Transform3D(bone.shape_basis(), bone.shape_center)
	limb.add_child(shape_node)
	var mesh := _make_mesh_node(bone)
	limb.add_child(mesh)
	_meshes.append(mesh)
	_mesh_owners.append(limb)
	if config.gravity_mode == RagdollConfig.GravityMode.GRAVITY_BODY:
		var gravity_body := GravityBody.new()
		gravity_body.channel = &"world"
		limb.add_child(gravity_body)
	var rest := Transform3D(Basis.IDENTITY, bone.joint_position)
	limb.transform = rest
	_rest_by_body[limb] = rest
	_physical.add_child(limb)
	_body_by_name[bone.bone_name] = limb
	bodies.append(limb)


func _make_mesh_node(bone: RagdollBoneSpec) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = spec.mesh_for(bone)
	mesh.material_override = spec.material()
	mesh.transform = Transform3D(bone.shape_basis(), bone.shape_center)
	_mesh_rest[mesh] = mesh.transform
	return mesh


func _add_follower(bone: RagdollBoneSpec) -> void:
	var anchor: RigidBody3D = _body_by_name.get(bone.parent)
	if anchor == null:
		return
	var mesh := _make_mesh_node(bone)
	var pivot := bone.joint_position - anchor.transform.origin
	var rest := Transform3D(bone.shape_basis(), bone.shape_center)
	mesh.transform = Transform3D(rest.basis, pivot + rest.origin)
	_mesh_rest[mesh] = mesh.transform
	anchor.add_child(mesh)
	_meshes.append(mesh)
	_mesh_owners.append(anchor)
	_followers.append(mesh)
	_follower_parent.append(anchor)
	_follower_pivot.append(pivot)
	_follower_rest.append(rest)


func _resolved_joint_kind(bone: RagdollBoneSpec) -> RagdollBoneSpec.JointKind:
	match config.joint_style:
		RagdollConfig.JointStyle.ALL_PIN:
			return RagdollBoneSpec.JointKind.PIN
		RagdollConfig.JointStyle.ALL_CONE_TWIST:
			return RagdollBoneSpec.JointKind.CONE_TWIST
		RagdollConfig.JointStyle.ALL_SIX_DOF:
			return RagdollBoneSpec.JointKind.SIX_DOF
	return bone.joint_kind


func _add_joint(bone: RagdollBoneSpec) -> void:
	var kind := _resolved_joint_kind(bone)
	if kind == RagdollBoneSpec.JointKind.NONE:
		return
	var joint: Joint3D
	var orientation := RagdollBoneSpec.basis_aligning(Vector3.RIGHT, bone.limb_direction())
	match kind:
		RagdollBoneSpec.JointKind.PIN:
			joint = PinJoint3D.new()
		RagdollBoneSpec.JointKind.HINGE:
			joint = _make_hinge(bone)
			orientation = RagdollBoneSpec.basis_aligning(Vector3.BACK, bone.hinge_axis.normalized())
		RagdollBoneSpec.JointKind.SIX_DOF:
			joint = _make_six_dof(bone)
			orientation = Basis.IDENTITY
		_:
			joint = _make_cone_twist(bone)
	joint.name = bone.bone_name
	joint.transform = Transform3D(orientation, bone.joint_position)
	joint.node_a = NodePath("../../%s" % bone.parent)
	joint.node_b = NodePath("../../%s" % bone.bone_name)
	joint.exclude_nodes_from_collision = true
	_joint_root.add_child(joint)
	joints.append(joint)


func _make_cone_twist(bone: RagdollBoneSpec) -> ConeTwistJoint3D:
	var joint := ConeTwistJoint3D.new()
	joint.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, deg_to_rad(bone.swing_degrees))
	joint.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, deg_to_rad(bone.twist_degrees))
	return joint


func _make_hinge(bone: RagdollBoneSpec) -> HingeJoint3D:
	var joint := HingeJoint3D.new()
	joint.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
	joint.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, deg_to_rad(bone.hinge_min_degrees))
	joint.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, deg_to_rad(bone.hinge_max_degrees))
	return joint


func _make_six_dof(bone: RagdollBoneSpec) -> Generic6DOFJoint3D:
	var joint := Generic6DOFJoint3D.new()
	var swing := deg_to_rad(maxf(bone.swing_degrees, bone.hinge_max_degrees))
	var twist := deg_to_rad(bone.twist_degrees)
	for axis in ["x", "y", "z"]:
		joint.call("set_flag_" + axis, Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
		joint.call("set_param_" + axis, Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
		joint.call("set_param_" + axis, Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)
		joint.call("set_flag_" + axis, Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
		var span := twist if axis == "x" else swing
		joint.call("set_param_" + axis, Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -span)
		joint.call("set_param_" + axis, Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, span)
	return joint
