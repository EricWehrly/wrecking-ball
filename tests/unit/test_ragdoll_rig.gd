extends GutTest
## RagdollRig: what it builds from a spec, the layer policy, the lifecycle (activate, freeze, release) and the events.

const GROUND_SCENE := "res://scenes/environment/ground.tscn"
const SETTLE_TICKS := 90
const SLEEP_TICK_LIMIT := 600

var _world: Node3D
var _config: RagdollConfig
var _activated: Array[RagdollActivated] = []
var _frozen: Array[RagdollFrozen] = []
var _released: Array[RagdollReleased] = []


func before_each() -> void:
	_activated.clear()
	_frozen.clear()
	_released.clear()
	EventBus.subscribe(RagdollActivated, _on_activated)
	EventBus.subscribe(RagdollFrozen, _on_frozen)
	EventBus.subscribe(RagdollReleased, _on_released)
	_config = RagdollConfig.new()
	_world = Node3D.new()
	add_child_autofree(_world)
	_world.add_child(load(GROUND_SCENE).instantiate())


func after_each() -> void:
	EventBus.reset()
	Gravity.reset()


func _on_activated(event: RagdollActivated) -> void:
	_activated.append(event)


func _on_frozen(event: RagdollFrozen) -> void:
	_frozen.append(event)


func _on_released(event: RagdollReleased) -> void:
	_released.append(event)


func _rig(bone_count: int = 11) -> RagdollRig:
	var rig := RagdollRig.create(RagdollSpec.humanoid(bone_count), _config)
	autofree(rig)
	return rig


func _drop(rig: RagdollRig, height: float = 0.5, impulse: Vector3 = Vector3.ZERO) -> void:
	rig.activate(_world, Transform3D(Basis.IDENTITY, Vector3(0, height, 0)), impulse)


func _run_ticks(count: int) -> void:
	for tick in count:
		await get_tree().physics_frame


func _run_until_asleep(rig: RagdollRig) -> void:
	var ticks := 0
	while not rig.is_asleep() and ticks < SLEEP_TICK_LIMIT:
		await get_tree().physics_frame
		ticks += 1


func _lowest_limb_height(rig: RagdollRig) -> float:
	var lowest := INF
	for limb in rig.bodies:
		lowest = minf(lowest, limb.global_position.y)
	return lowest


func test_builds_one_body_per_physical_bone_and_one_joint_per_child() -> void:
	for count in [3, 6, 11, 15, 22]:
		var rig := _rig(count)
		assert_eq(rig.body_count(), count)
		assert_eq(rig.joint_count(), count - 1, "%d-bone rig joints" % count)


func test_a_rig_is_parked_until_activated() -> void:
	var rig := _rig()
	assert_eq(rig.state, RagdollRig.State.PARKED)
	assert_false(rig.is_inside_tree())
	_drop(rig)
	assert_eq(rig.state, RagdollRig.State.ACTIVE)
	assert_true(rig.is_inside_tree())
	assert_eq(_activated.size(), 1)


func test_layers_follow_the_config() -> void:
	var off := _rig(6)
	_config.collide_with_other_ragdolls = true
	var on := _rig(6)
	assert_eq(off.bodies[0].collision_layer, RagdollConfig.RAGDOLL_LAYER)
	assert_eq(off.bodies[0].collision_mask & RagdollConfig.RAGDOLL_LAYER, 0)
	assert_eq(on.bodies[0].collision_mask & RagdollConfig.RAGDOLL_LAYER, RagdollConfig.RAGDOLL_LAYER)


func test_joint_style_overrides_the_spec() -> void:
	_config.joint_style = RagdollConfig.JointStyle.ALL_PIN
	var rig := _rig(11)
	for joint in rig.joints:
		assert_true(joint is PinJoint3D, "%s is a pin" % joint.name)


func test_a_dropped_rig_comes_to_rest_on_the_ground_without_sinking() -> void:
	var rig := _rig(11)
	_drop(rig, 0.4)
	await _run_ticks(SETTLE_TICKS)
	assert_gt(_lowest_limb_height(rig), -0.02, "no limb below the floor surface")
	assert_lt(rig.body(&"pelvis").global_position.y, 0.6, "the doll lies down")


func test_joints_hold_the_limbs_together() -> void:
	var rig := _rig(11)
	_drop(rig, 0.4, Vector3(0, 10, 0))
	await _run_ticks(40)
	var chest := rig.body(&"chest").global_position
	var pelvis := rig.body(&"pelvis").global_position
	assert_lt(chest.distance_to(pelvis), 0.5, "chest and pelvis stay within a body length")


func test_a_shot_impulse_moves_the_doll() -> void:
	var rig := _rig(11)
	_drop(rig, 0.5, Vector3(40, 0, 0))
	await _run_ticks(10)
	assert_gt(rig.body(&"chest").linear_velocity.x, 1.0)


func test_a_spread_shot_gives_every_limb_the_same_velocity() -> void:
	var rig := _rig(11)
	_drop(rig, 1.0)
	rig.apply_shot(Vector3(0, 0, 11.0), &"", 0.0)
	await _run_ticks(1)
	var total_mass := 0.0
	for limb in rig.bodies:
		total_mass += limb.mass
	for limb in rig.bodies:
		var velocity: Vector3 = PhysicsServer3D.body_get_state(limb.get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)
		assert_almost_eq(velocity.z, 11.0 / total_mass, 0.05, "%s leaves with the shared velocity" % limb.name)


func test_dolls_without_ragdoll_collision_pass_through_each_other() -> void:
	var first := _rig(6)
	var second := _rig(6)
	_drop(first, 0.3)
	_drop(second, 0.3)
	await _run_ticks(SETTLE_TICKS)
	var apart := first.body(&"torso").global_position.distance_to(second.body(&"torso").global_position)
	assert_lt(apart, 0.2, "two dolls dropped at the same spot lie on top of each other")


## The doll must be asleep first: at SETTLE_TICKS it is still sliding (~0.3 m in the next 40 ticks), and which pose it
## reaches by then varies with physics state left by earlier tests. A sleeping doll only moves when the ball wakes it.
func test_a_ball_still_pushes_a_ragdoll_with_default_ball_layers() -> void:
	var rig := _rig(6)
	_drop(rig, 0.3)
	await _run_until_asleep(rig)
	assert_true(rig.is_asleep(), "the doll came to rest before the ball arrived")
	var ball := RigidBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	ball.add_child(shape)
	_world.add_child(ball)
	var before := rig.body(&"torso").global_position
	ball.global_position = Vector3(before.x - 3.0, 0.5, before.z)
	ball.linear_velocity = Vector3(12, 0, 0)
	await _run_ticks(40)
	assert_gt(rig.body(&"torso").global_position.x, before.x + 0.05, "the torso was shoved along +X")
	ball.queue_free()


func test_keep_static_freezes_the_limbs_in_place_and_keeps_collision() -> void:
	var rig := _rig(6)
	_drop(rig, 0.3)
	await _run_ticks(20)
	rig.freeze(RagdollConfig.FreezeMode.KEEP_STATIC)
	assert_eq(rig.state, RagdollRig.State.FROZEN)
	assert_true(rig.bodies[0].freeze)
	assert_ne(rig.bodies[0].collision_layer, 0)
	assert_eq(_frozen.size(), 1)


func test_ghost_freeze_removes_collision() -> void:
	var rig := _rig(6)
	_drop(rig, 0.3)
	rig.freeze(RagdollConfig.FreezeMode.GHOST)
	assert_eq(rig.bodies[0].collision_layer, 0)
	assert_eq(rig.bodies[0].collision_mask, 0)


func test_bake_leaves_meshes_in_the_scene_and_no_bodies() -> void:
	var rig := _rig(6)
	_drop(rig, 0.3)
	await _run_ticks(20)
	rig.freeze(RagdollConfig.FreezeMode.BAKE)
	assert_false(rig.bodies[0].is_inside_tree(), "bodies left the physics world")
	var meshes := rig.find_children("*", "MeshInstance3D", true, false)
	assert_eq(meshes.size(), 6)
	assert_true((meshes[0] as MeshInstance3D).is_inside_tree())


func test_release_parks_and_a_rig_can_be_used_again() -> void:
	var rig := _rig(6)
	for mode in RagdollConfig.FreezeMode.values():
		_drop(rig, 0.3)
		await _run_ticks(5)
		rig.freeze(mode)
		rig.release()
		assert_eq(rig.state, RagdollRig.State.PARKED, "released after freeze mode %d" % mode)
		assert_false(rig.is_inside_tree())
		assert_false(rig.bodies[0].freeze)
	_drop(rig, 0.3)
	await _run_ticks(5)
	assert_eq(rig.state, RagdollRig.State.ACTIVE)
	assert_almost_eq(rig.body(&"torso").global_position.x, 0.0, 0.3)
	assert_eq(_released.size(), 3)


func test_batched_gravity_follows_a_rotated_channel() -> void:
	_config.gravity_mode = RagdollConfig.GravityMode.BATCHED
	var rig := _rig(6)
	Gravity.set_channel_frame(&"world", GravityFrame.new(Vector3.RIGHT, 20.0), 0.0)
	_drop(rig, 5.0)
	await _run_ticks(30)
	assert_gt(rig.body(&"torso").linear_velocity.x, 4.0, "falling toward +X")
	assert_lt(absf(rig.body(&"torso").linear_velocity.y), 2.0, "not falling along Y")


func test_gravity_body_mode_follows_a_rotated_channel() -> void:
	_config.gravity_mode = RagdollConfig.GravityMode.GRAVITY_BODY
	var rig := _rig(6)
	Gravity.set_channel_frame(&"world", GravityFrame.new(Vector3.RIGHT, 20.0), 0.0)
	_drop(rig, 5.0)
	await _run_ticks(30)
	assert_gt(rig.body(&"torso").linear_velocity.x, 4.0)
