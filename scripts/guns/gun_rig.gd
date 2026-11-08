class_name GunRig
extends Node3D
## Child of the ball. Owns the bonding points, attaches and detaches guns, and applies the resulting size and mass to
## the ball. `mode` is how attached guns exist in the physics world (see docs/GUN_SPIKE.md for what each costs).

## KINEMATIC_BODY and VISUAL_ONLY roll on a sphere that covers the gun layer; KINEMATIC_BODY also gives each gun a hit body
## on its own layer that follows the ball and never touches the ground.
enum Mode { COLLISION_CHILD, JOINTED_BODY, KINEMATIC_BODY, VISUAL_ONLY }

const SOCKET_CAPACITY := 400
const GUN_LAYER := 1 << 6
const WORLD_MASK := 1
const GROUND_RAY_MARGIN := 0.1
const EJECT_SPEED := 3.0
const EJECT_COOLDOWN := 1.0

@export var mode: Mode = Mode.VISUAL_ONLY
@export var min_bonds: int = 2
@export var hold_seconds: float = 0.5
@export var magnet_range: float = 2.0
@export var pull_speed: float = 4.0
@export var snap_distance: float = 0.1
@export var default_spec: GunSpec
## Radius grows in steps of this size, so most attaches add one shape instead of moving every gun.
@export var radius_step: float = 0.05

var current_load: GunLoad = GunLoad.new()

var _ball: Ball
var _core_shape_node: CollisionShape3D
var _core_mesh: MeshInstance3D
var _ground_ray: RayCast3D
var _lattice: GunSocketLattice
var _socket_guns: Array[Gun] = []
var _reservations: Dictionary = {}
var _attached: Array[Gun] = []
var _interior: Array[Gun] = []
var _pulling: Array[Gun] = []
var _kinematic_guns: Array[Gun] = []
var _synced_layout: Vector3 = Vector3(-1, -1, -1)
var _layout_stamp: int = 0


func _ready() -> void:
	_ball = get_parent() as Ball
	assert(_ball != null, "GunRig belongs under a Ball")
	if default_spec == null:
		default_spec = GunSpec.new()
	_lattice = GunSocketLattice.for_capacity(SOCKET_CAPACITY)
	_socket_guns.resize(SOCKET_CAPACITY)
	_core_shape_node = _ball.get_node("CollisionShape3D")
	_core_shape_node.shape = SphereShape3D.new()
	_core_mesh = _ball.get_node("MeshInstance3D")
	_ground_ray = _ball.get_node("GroundRay")
	_apply_load()


func _physics_process(delta: float) -> void:
	if mode == Mode.KINEMATIC_BODY:
		_sync_kinematic_bodies()
	elif mode == Mode.JOINTED_BODY:
		_apply_gravity_to_gun_bodies()
	_find_new_pulls()
	_advance_pulls(delta)


func set_mode(new_mode: Mode) -> void:
	mode = new_mode
	_after_arrangement_changed()


func attached_count() -> int:
	return _attached.size()


func interior_count() -> int:
	return _interior.size()


func attached_guns() -> Array[Gun]:
	return _attached.duplicate()


func socket_occupant(socket_index: int) -> Gun:
	return _socket_guns[socket_index]


func shell_radius() -> float:
	return current_load.radius


func outer_radius() -> float:
	return current_load.radius + _shell_height()


func socket_local_position(socket_index: int) -> Vector3:
	return _lattice.directions[socket_index] * (current_load.radius + _shell_height() * 0.5)


## Bonds a gun at `socket_index` would have: the core, plus every occupied neighbouring socket. An empty ball bonds
## its first gun to the core alone so the arrangement can start.
func bonds_at(socket_index: int) -> int:
	var bonds := 1
	for neighbour in _lattice.neighbours[socket_index]:
		if _socket_guns[neighbour] != null:
			bonds += 1
	if _attached.is_empty():
		bonds = maxi(bonds, min_bonds)
	return bonds


func can_bond_at(socket_index: int) -> bool:
	return _socket_guns[socket_index] == null and bonds_at(socket_index) >= min_bonds


func nearest_bondable_socket(local_direction: Vector3) -> int:
	return _lattice.nearest(local_direction.normalized(), _is_bondable_unreserved)


## Magnetic pickup: the gun is pulled to the nearest bondable socket, must hold its bonds for `hold_seconds`, then
## attaches. Returns false when the gun cannot be pulled or no socket would bond it.
func begin_pull(gun: Gun) -> bool:
	if not gun.can_be_pulled():
		return false
	var socket_index := nearest_bondable_socket(_ball.to_local(gun.global_position))
	if socket_index < 0:
		return false
	_reservations[socket_index] = gun
	gun.socket_index = socket_index
	gun.hold_elapsed = 0.0
	gun.set_state(Gun.State.PULLED)
	_pulling.append(gun)
	return true


## Attaches without a pull or a hold. Respects the bond rule unless `ignore_bonds`. Returns false if it could not.
func attach_now(gun: Gun, socket_index: int = -1, ignore_bonds: bool = false) -> bool:
	if socket_index < 0:
		socket_index = nearest_bondable_socket(_ball.to_local(gun.global_position))
	if socket_index < 0 or _socket_guns[socket_index] != null:
		return false
	if not ignore_bonds and bonds_at(socket_index) < min_bonds:
		return false
	_release_reservation(gun)
	_place_on_socket(gun, socket_index)
	_finish_attach(gun, socket_index)
	return true


func attach_interior(gun: Gun) -> void:
	_release_reservation(gun)
	_reparent_to_rig(gun)
	gun.visible = false
	gun.placement = Gun.Placement.INTERIOR
	gun.socket_index = -1
	gun.set_state(Gun.State.ATTACHED)
	_interior.append(gun)
	_after_arrangement_changed()
	EventBus.emit(GunAttached.new(gun, _ball, -1))


func detach(gun: Gun) -> bool:
	if gun.state != Gun.State.ATTACHED or gun.get_parent() != self:
		return false
	var socket_index := gun.socket_index
	var outward := Vector3.UP
	if gun.placement == Gun.Placement.INTERIOR:
		_interior.erase(gun)
	else:
		outward = _ball.global_basis * _lattice.directions[socket_index]
		_attached.erase(gun)
		_socket_guns[socket_index] = null
		_free_physical(gun)
	var world_transform := gun.global_transform
	remove_child(gun)
	_ball.get_parent().add_child(gun)
	gun.global_transform = world_transform
	gun.visible = true
	gun.placement = Gun.Placement.SURFACE
	gun.placed_layout = -1
	gun.release(_ball.linear_velocity + outward * EJECT_SPEED, EJECT_COOLDOWN)
	_after_arrangement_changed()
	EventBus.emit(GunDetached.new(gun, _ball, socket_index))
	return true


## Builds `count` more guns spread evenly over the ball, bypassing pull, hold and the bond rule. For restoring a saved
## arrangement, dev scenes and the spike's measurements.
func fill_evenly(count: int, spec: GunSpec = null) -> void:
	var added: Array[Gun] = []
	for index in count:
		var gun := Gun.new()
		gun.spec = spec if spec != null else default_spec
		_ball.get_parent().add_child(gun)
		_place_on_socket(gun, _lattice.fill_order[_attached.size()])
		added.append(gun)
	_after_arrangement_changed()
	for gun in added:
		EventBus.emit(GunAttached.new(gun, _ball, gun.socket_index))


func clear_guns() -> void:
	for gun in _attached:
		_free_physical(gun)
		gun.queue_free()
	for gun in _interior:
		gun.queue_free()
	_attached.clear()
	_interior.clear()
	_pulling.clear()
	_reservations.clear()
	_socket_guns.fill(null)
	_after_arrangement_changed()


func _shell_height() -> float:
	return default_spec.size.y if not _attached.is_empty() else 0.0


func _is_bondable_unreserved(socket_index: int) -> bool:
	return can_bond_at(socket_index) and not _reservations.has(socket_index)


func _place_on_socket(gun: Gun, socket_index: int) -> void:
	_reparent_to_rig(gun)
	gun.socket_index = socket_index
	gun.placement = Gun.Placement.SURFACE
	gun.set_state(Gun.State.ATTACHED)
	_socket_guns[socket_index] = gun
	_attached.append(gun)


func _finish_attach(gun: Gun, socket_index: int) -> void:
	_after_arrangement_changed()
	EventBus.emit(GunAttached.new(gun, _ball, socket_index))


func _reparent_to_rig(gun: Gun) -> void:
	if gun.get_parent() != null:
		gun.get_parent().remove_child(gun)
	add_child(gun)
	gun.set_physics_process(false)


func _release_reservation(gun: Gun) -> void:
	if gun.socket_index >= 0 and _reservations.get(gun.socket_index) == gun:
		_reservations.erase(gun.socket_index)
	_pulling.erase(gun)


func _find_new_pulls() -> void:
	var reach := outer_radius() + magnet_range
	for node in get_tree().get_nodes_in_group(Gun.FREE_GROUP):
		var gun := node as Gun
		if gun.can_be_pulled() and gun.global_position.distance_to(_ball.global_position) <= reach:
			begin_pull(gun)


func _advance_pulls(delta: float) -> void:
	for gun in _pulling.duplicate():
		if gun.state == Gun.State.PULLED:
			_pull_toward_socket(gun, delta)
		elif gun.state == Gun.State.HOLDING:
			_hold_at_socket(gun, delta)


func _pull_toward_socket(gun: Gun, delta: float) -> void:
	var target := _ball.to_global(socket_local_position(gun.socket_index))
	var offset := target - gun.global_position
	var distance := offset.length()
	if distance <= snap_distance:
		gun.global_position = target
		gun.hold_elapsed = 0.0
		gun.set_state(Gun.State.HOLDING)
		return
	var closeness := 1.0 - clampf(distance / (outer_radius() + magnet_range), 0.0, 1.0)
	var step := minf(pull_speed * (1.0 + 2.0 * closeness) * delta, distance)
	gun.global_position += offset / distance * step


func _hold_at_socket(gun: Gun, delta: float) -> void:
	if bonds_at(gun.socket_index) < min_bonds:
		_release_reservation(gun)
		gun.hold_elapsed = 0.0
		gun.set_state(Gun.State.FREE)
		return
	gun.global_position = _ball.to_global(socket_local_position(gun.socket_index))
	gun.hold_elapsed += delta
	if gun.hold_elapsed >= hold_seconds:
		var socket_index := gun.socket_index
		_release_reservation(gun)
		_place_on_socket(gun, socket_index)
		_finish_attach(gun, socket_index)


func _after_arrangement_changed() -> void:
	_apply_load()
	_sync_physical()


func _apply_load() -> void:
	var footprint_total := 0.0
	var interior_volume_total := 0.0
	var mass_total := 0.0
	var separate_mass := 0.0
	for gun in _attached:
		footprint_total += gun.spec.footprint_area()
		mass_total += gun.spec.mass
		if mode == Mode.JOINTED_BODY:
			separate_mass += gun.spec.mass
	for gun in _interior:
		interior_volume_total += gun.spec.volume()
		mass_total += gun.spec.mass
	current_load = GunLoad.compute(footprint_total, interior_volume_total, mass_total, _attached.size(), _interior.size(), radius_step)
	_ball.mass = current_load.mass - separate_mass
	var collision_radius := current_load.radius
	if mode == Mode.VISUAL_ONLY or mode == Mode.KINEMATIC_BODY:
		collision_radius += _shell_height() * 0.5
	(_core_shape_node.shape as SphereShape3D).radius = collision_radius
	_core_mesh.scale = Vector3.ONE * (current_load.radius / GunLoad.BASE_RADIUS)
	_ground_ray.target_position = Vector3(0, -(maxf(outer_radius(), collision_radius) + GROUND_RAY_MARGIN), 0)
	EventBus.emit(GunLoadChanged.new(_ball, current_load))


func _sync_physical() -> void:
	var layout := Vector3(current_load.radius, _shell_height(), float(mode))
	if not layout.is_equal_approx(_synced_layout):
		_synced_layout = layout
		_layout_stamp += 1
	for gun in _attached:
		if gun.placed_layout == _layout_stamp:
			continue
		_free_physical(gun)
		gun.position = socket_local_position(gun.socket_index)
		gun.basis = _outward_basis(_lattice.directions[gun.socket_index])
		_create_physical(gun)
		gun.placed_layout = _layout_stamp


func _create_physical(gun: Gun) -> void:
	match mode:
		Mode.COLLISION_CHILD:
			var shape_node := CollisionShape3D.new()
			shape_node.shape = gun.spec.collision_shape()
			shape_node.transform = gun.transform
			_ball.add_child(shape_node)
			gun.collision_node = shape_node
		Mode.JOINTED_BODY:
			_create_jointed_body(gun)
		Mode.KINEMATIC_BODY:
			var body := AnimatableBody3D.new()
			body.sync_to_physics = true
			_configure_gun_body(body, gun)
			_ball.get_parent().add_child(body)
			body.global_transform = _ball.global_transform * gun.transform
			gun.collision_node = body
			_kinematic_guns.append(gun)


func _create_jointed_body(gun: Gun) -> void:
	var body := RigidBody3D.new()
	body.mass = gun.spec.mass
	body.gravity_scale = 0.0
	_configure_gun_body(body, gun)
	var world := _ball.get_parent()
	world.add_child(body)
	body.global_transform = _ball.global_transform * gun.transform
	var joint := Generic6DOFJoint3D.new()
	world.add_child(joint)
	joint.global_position = body.global_position
	joint.node_a = joint.get_path_to(_ball)
	joint.node_b = joint.get_path_to(body)
	for axis in ["x", "y", "z"]:
		joint.call("set_flag_" + axis, Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
		joint.call("set_flag_" + axis, Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
		joint.call("set_param_" + axis, Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
		joint.call("set_param_" + axis, Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)
		joint.call("set_param_" + axis, Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, 0.0)
		joint.call("set_param_" + axis, Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, 0.0)
	gun.collision_node = body
	gun.joint_node = joint


func _configure_gun_body(body: PhysicsBody3D, gun: Gun) -> void:
	body.collision_layer = GUN_LAYER
	body.collision_mask = WORLD_MASK
	body.add_collision_exception_with(_ball)
	var shape_node := CollisionShape3D.new()
	shape_node.shape = gun.spec.collision_shape()
	body.add_child(shape_node)


func _free_physical(gun: Gun) -> void:
	for node: Node in [gun.collision_node, gun.joint_node]:
		if node != null and is_instance_valid(node):
			node.get_parent().remove_child(node)
			node.queue_free()
	_kinematic_guns.erase(gun)
	gun.collision_node = null
	gun.joint_node = null


## Gun bodies feel the ball's gravity, not the engine's, or a rotated world pulls them off the ball.
func _apply_gravity_to_gun_bodies() -> void:
	if _ball.sleeping:
		return
	var acceleration := _ball.gravity_acceleration()
	for gun in _attached:
		(gun.collision_node as RigidBody3D).apply_central_force(acceleration * gun.spec.mass)


func _sync_kinematic_bodies() -> void:
	var ball_transform := _ball.global_transform
	for gun in _kinematic_guns:
		gun.collision_node.global_transform = ball_transform * gun.transform


func _outward_basis(direction: Vector3) -> Basis:
	var helper := Vector3.RIGHT if absf(direction.x) < 0.9 else Vector3.FORWARD
	var x_axis := helper.cross(direction).normalized()
	var z_axis := x_axis.cross(direction)
	return Basis(x_axis, direction, z_axis)
