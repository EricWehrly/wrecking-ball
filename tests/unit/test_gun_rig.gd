extends GutTest

const GUN_BALL_SCENE := "res://scenes/guns/gun_ball.tscn"

var _world: Node3D
var _ball: Ball
var _rig: GunRig
var _attached_events: Array[GunAttached] = []
var _detached_events: Array[GunDetached] = []
var _load_events: Array[GunLoadChanged] = []


func before_each() -> void:
	_attached_events.clear()
	_detached_events.clear()
	_load_events.clear()
	EventBus.subscribe(GunAttached, _on_attached)
	EventBus.subscribe(GunDetached, _on_detached)
	EventBus.subscribe(GunLoadChanged, _on_load_changed)
	_world = Node3D.new()
	add_child_autofree(_world)
	_ball = load(GUN_BALL_SCENE).instantiate()
	_ball.freeze = true
	_world.add_child(_ball)
	_rig = _ball.get_node("GunRig")
	_rig.mode = GunRig.Mode.COLLISION_CHILD


func after_each() -> void:
	EventBus.reset()


func _on_attached(event: GunAttached) -> void:
	_attached_events.append(event)


func _on_detached(event: GunDetached) -> void:
	_detached_events.append(event)


func _on_load_changed(event: GunLoadChanged) -> void:
	_load_events.append(event)


func _new_gun(at: Vector3 = Vector3.ZERO) -> Gun:
	var gun := Gun.new()
	_world.add_child(gun)
	gun.global_position = at
	return gun


func _neighbour_of(socket_index: int) -> int:
	return _rig._lattice.neighbours[socket_index][0]


func _far_from(socket_index: int) -> int:
	var direction: Vector3 = _rig._lattice.directions[socket_index]
	return _rig._lattice.nearest(-direction, _always)


func _always(_index: int) -> bool:
	return true


func _shape_nodes_on_ball() -> int:
	var count := 0
	for child in _ball.get_children():
		if child is CollisionShape3D:
			count += 1
	return count


func test_the_first_gun_bonds_to_the_core_alone() -> void:
	var gun := _new_gun(Vector3(0, 1, 0))
	assert_true(_rig.attach_now(gun))
	assert_eq(_rig.attached_count(), 1)
	assert_eq(gun.state, Gun.State.ATTACHED)


func test_a_gun_needs_two_bonds_after_the_first() -> void:
	var first := _new_gun()
	_rig.attach_now(first, 0)
	var lonely := _new_gun()
	assert_false(_rig.attach_now(lonely, _far_from(0)), "only the core bond: one bond")
	var adjacent := _new_gun()
	assert_true(_rig.attach_now(adjacent, _neighbour_of(0)), "core plus one neighbouring gun: two bonds")


func test_an_occupied_socket_is_refused() -> void:
	_rig.attach_now(_new_gun(), 0)
	assert_false(_rig.attach_now(_new_gun(), 0, true))


func test_attach_emits_an_event_with_the_socket() -> void:
	var gun := _new_gun()
	_rig.attach_now(gun, 7)
	assert_eq(_attached_events.size(), 1)
	assert_eq(_attached_events[0].gun, gun)
	assert_eq(_attached_events[0].socket_index, 7)
	assert_eq(_attached_events[0].ball, _ball)


func test_attach_moves_the_gun_onto_the_ball_and_detach_frees_the_socket() -> void:
	var gun := _new_gun()
	_rig.attach_now(gun, 3)
	assert_eq(gun.get_parent(), _rig)
	assert_eq(_rig.socket_occupant(3), gun)
	assert_true(_rig.detach(gun))
	assert_null(_rig.socket_occupant(3))
	assert_eq(_rig.attached_count(), 0)
	assert_eq(gun.get_parent(), _world)
	assert_eq(gun.state, Gun.State.FREE)


func test_detach_emits_an_event_and_the_gun_ignores_the_magnet_for_a_while() -> void:
	var gun := _new_gun()
	_rig.attach_now(gun, 3)
	_rig.detach(gun)
	assert_eq(_detached_events.size(), 1)
	assert_eq(_detached_events[0].socket_index, 3)
	assert_false(gun.can_be_pulled())
	assert_false(_rig.begin_pull(gun))


func test_detaching_a_gun_that_is_not_attached_does_nothing() -> void:
	assert_false(_rig.detach(_new_gun()))
	assert_eq(_detached_events.size(), 0)


func test_a_pulled_gun_attaches_only_after_the_hold() -> void:
	var gun := _new_gun(Vector3(0, 1.0, 0))
	for frame in 8:
		await get_tree().physics_frame
	assert_ne(gun.state, Gun.State.ATTACHED, "still on its way or holding")
	assert_eq(_rig.attached_count(), 0)
	for frame in 120:
		await get_tree().physics_frame
	assert_eq(gun.state, Gun.State.ATTACHED)
	assert_eq(_rig.attached_count(), 1)
	assert_eq(_attached_events.size(), 1)


func test_the_hold_lasts_about_half_a_second() -> void:
	var gun := _new_gun(Vector3(0, 0.7, 0))
	var frames_until_holding := 0
	while gun.state != Gun.State.HOLDING and frames_until_holding < 300:
		await get_tree().physics_frame
		frames_until_holding += 1
	assert_eq(gun.state, Gun.State.HOLDING)
	var holding_frames := 0
	while gun.state == Gun.State.HOLDING and holding_frames < 300:
		await get_tree().physics_frame
		holding_frames += 1
	var held_seconds := holding_frames / float(Engine.physics_ticks_per_second)
	assert_between(held_seconds, _rig.hold_seconds - 0.05, _rig.hold_seconds + 0.1)
	assert_eq(gun.state, Gun.State.ATTACHED)


func test_a_gun_that_loses_its_bonds_while_held_is_let_go() -> void:
	var anchor := _new_gun()
	_rig.attach_now(anchor, 0)
	_rig.attach_now(_new_gun(), _far_from(0), true)
	var neighbour_socket := _neighbour_of(0)
	var late_gun := _new_gun(_ball.to_global(_rig.socket_local_position(neighbour_socket)))
	var frames := 0
	while late_gun.state != Gun.State.HOLDING and frames < 120:
		await get_tree().physics_frame
		frames += 1
	assert_eq(late_gun.state, Gun.State.HOLDING)
	_rig.detach(anchor)
	await get_tree().physics_frame
	assert_eq(late_gun.state, Gun.State.FREE, "no neighbour left: one bond, not two")
	assert_eq(late_gun.hold_elapsed, 0.0)


func test_collision_child_mode_adds_a_shape_per_gun_and_removes_it_on_detach() -> void:
	_rig.mode = GunRig.Mode.COLLISION_CHILD
	_rig.fill_evenly(20)
	assert_eq(_shape_nodes_on_ball(), 21, "core plus 20 guns")
	_rig.detach(_rig.attached_guns()[0])
	assert_eq(_shape_nodes_on_ball(), 20)


func test_jointed_mode_adds_a_body_and_joint_per_gun() -> void:
	_rig.mode = GunRig.Mode.JOINTED_BODY
	_rig.fill_evenly(10)
	var bodies := 0
	var joints := 0
	for child in _world.get_children():
		bodies += 1 if child is RigidBody3D and child != _ball else 0
		joints += 1 if child is Generic6DOFJoint3D else 0
	assert_eq(bodies, 10)
	assert_eq(joints, 10)
	_rig.clear_guns()
	for child in _world.get_children():
		assert_false(child is Generic6DOFJoint3D)


func test_fill_grows_the_ball_and_changes_its_mass() -> void:
	_rig.fill_evenly(100)
	var spec := GunSpec.new()
	var expected := GunLoad.compute(100 * spec.footprint_area(), 0.0, 100 * spec.mass, 100, 0, _rig.radius_step)
	assert_almost_eq(_rig.current_load.radius, expected.radius, 0.0001)
	assert_gt(_rig.current_load.radius, GunLoad.BASE_RADIUS)
	assert_almost_eq(_ball.mass, expected.mass, 0.0001)
	assert_almost_eq((_ball.get_node("CollisionShape3D").shape as SphereShape3D).radius, expected.radius, 0.0001)


func test_the_ground_ray_reaches_past_the_outermost_gun() -> void:
	_rig.fill_evenly(200)
	var reach := -(_ball.get_node("GroundRay") as RayCast3D).target_position.y
	assert_gt(reach, _rig.outer_radius())


func test_jointed_mode_leaves_the_gun_mass_on_the_gun_bodies() -> void:
	_rig.mode = GunRig.Mode.JOINTED_BODY
	_rig.fill_evenly(40)
	assert_almost_eq(_ball.mass + 40 * _rig.default_spec.mass, _rig.current_load.mass, 0.0001)


func test_visual_only_mode_makes_the_sphere_cover_the_gun_layer() -> void:
	_rig.mode = GunRig.Mode.VISUAL_ONLY
	_rig.fill_evenly(100)
	var sphere := _ball.get_node("CollisionShape3D").shape as SphereShape3D
	assert_almost_eq(sphere.radius, _rig.current_load.radius + _rig.default_spec.size.y * 0.5, 0.0001)
	assert_eq(_shape_nodes_on_ball(), 1)


func test_detaching_all_guns_returns_the_plain_ball() -> void:
	_rig.fill_evenly(60)
	for gun in _rig.attached_guns():
		_rig.detach(gun)
	assert_eq(_rig.current_load.radius, GunLoad.BASE_RADIUS)
	assert_almost_eq(_ball.mass, GunLoad.BASE_MASS, 0.0001)


func test_load_change_events_follow_every_change() -> void:
	_rig.fill_evenly(5)
	var after_fill := _load_events.size()
	assert_gt(after_fill, 0)
	_rig.detach(_rig.attached_guns()[0])
	assert_eq(_load_events.size(), after_fill + 1)
	assert_eq(_load_events.back().gun_load.surface_count, 4)


func test_interior_guns_add_mass_without_a_socket_and_shrink_the_ball_against_surface_guns() -> void:
	for index in 100:
		_rig.attach_interior(_new_gun())
	assert_eq(_rig.interior_count(), 100)
	assert_eq(_rig.attached_count(), 0)
	var interior_load := _rig.current_load
	assert_almost_eq(_ball.mass, interior_load.mass, 0.0001)
	_rig.clear_guns()
	_rig.fill_evenly(100)
	assert_lt(interior_load.radius, _rig.current_load.radius)
	assert_gt(interior_load.density, _rig.current_load.density)


func test_even_fill_spreads_guns_over_the_whole_sphere() -> void:
	_rig.fill_evenly(8)
	var centre := Vector3.ZERO
	for gun in _rig.attached_guns():
		centre += gun.position.normalized()
	assert_lt((centre / 8.0).length(), 0.35, "the guns do not lean to one side")


func test_adding_a_gun_that_does_not_change_the_radius_leaves_the_other_shapes_alone() -> void:
	_rig.fill_evenly(60)
	var first_shape: CollisionShape3D = _rig.attached_guns()[0].collision_node
	var transform_before := first_shape.transform
	var radius_before := _rig.current_load.radius
	var extra := _new_gun()
	_rig.attach_now(extra, _rig._lattice.fill_order[60], true)
	assert_eq(_rig.current_load.radius, radius_before, "one more gun stays inside the same radius step")
	assert_eq(first_shape.transform, transform_before)
	assert_not_null(extra.collision_node)


func test_a_detached_gun_is_placed_again_when_it_reattaches() -> void:
	var gun := _new_gun()
	_rig.attach_now(gun, 5)
	_rig.detach(gun)
	assert_true(_rig.attach_now(gun, 9, true))
	assert_not_null(gun.collision_node)
	assert_eq(gun.collision_node.transform, gun.transform)


func test_the_default_mode_rolls_on_a_sphere_with_no_gun_shapes() -> void:
	var fresh: Ball = load(GUN_BALL_SCENE).instantiate()
	_world.add_child(fresh)
	var fresh_rig: GunRig = fresh.get_node("GunRig")
	assert_eq(fresh_rig.mode, GunRig.Mode.VISUAL_ONLY)
	fresh_rig.fill_evenly(30)
	var shapes := 0
	for child in fresh.get_children():
		shapes += 1 if child is CollisionShape3D else 0
	assert_eq(shapes, 1)


func test_kinematic_hit_bodies_do_not_collide_with_the_ball() -> void:
	_rig.set_mode(GunRig.Mode.KINEMATIC_BODY)
	_rig.fill_evenly(10)
	var body := _rig.attached_guns()[0].collision_node as AnimatableBody3D
	assert_true(body.get_collision_exceptions().has(_ball))
	assert_eq(body.collision_layer, GunRig.GUN_LAYER)
