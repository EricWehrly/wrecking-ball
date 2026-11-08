class_name ForceZone
extends Area3D
## Volume that changes how the ball moves while it is inside: traction, drag, a moving surface, or wind.
## Vectors are in the zone's local space, so rotating the zone aims the belt or fan.

@export_group("Surface")
## Multiplier on drive and braking force; low values make the ball slide.
@export_range(0.0, 2.0, 0.01) var grip: float = 1.0
## Multiplier on the scheme's max speed.
@export_range(0.1, 3.0, 0.01) var speed_cap_scale: float = 1.0
## Horizontal velocity lost per second (mud, water).
@export var drag: float = 0.0
## Ground velocity the surface drags a grounded ball toward, in m/s.
@export var belt_velocity: Vector3 = Vector3.ZERO
@export var belt_strength: float = 6.0

@export_group("Wind")
## Acceleration in m/s^2.
@export var wind_acceleration: Vector3 = Vector3.ZERO
## Fade the wind to nothing along its direction across the zone (a fan's reach).
@export var wind_taper: bool = false
## Upward acceleration as a multiple of gravity (1 = hover).
@export var lift: float = 0.0


## Rigid bodies other than the ball that are inside the zone, keyed by body with their GravityBody child (or null).
## Belts, drag, wind and lift act on them too; the gravity frame comes from the GravityBody when there is one,
## else from the world channel.
var _rigid_bodies: Dictionary = {}


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	set_physics_process(false)


func _physics_process(_delta: float) -> void:
	var world_frame := Gravity.channel_frame(&"world")
	var wakes := _wakes_sleepers()
	for body: RigidBody3D in _rigid_bodies:
		if body.sleeping and not wakes:
			continue
		var gravity_body: GravityBody = _rigid_bodies[body]
		var frame := gravity_body.frame() if gravity_body != null else world_frame
		_apply_to(body, frame, frame.acceleration(), true)


func apply_forces(ball: Ball, _delta: float) -> void:
	_apply_to(ball, ball.gravity_frame(), ball.gravity_acceleration(), ball.is_grounded)


## A belt or wind that acts on a sleeping body wakes it, so a body at rest in one is never left behind.
func _wakes_sleepers() -> bool:
	return belt_velocity != Vector3.ZERO or wind_acceleration != Vector3.ZERO or lift != 0.0


func _apply_to(body: RigidBody3D, frame: GravityFrame, gravity_acceleration: Vector3, grounded: bool) -> void:
	var horizontal := frame.horizontal(body.linear_velocity)
	if drag > 0.0:
		body.apply_central_force(-horizontal * drag * body.mass)
	if belt_velocity != Vector3.ZERO and grounded:
		var target := frame.horizontal(global_basis * belt_velocity)
		body.apply_central_force((target - horizontal) * belt_strength * body.mass)
	if wind_acceleration != Vector3.ZERO:
		body.apply_central_force(global_basis * wind_acceleration * _wind_scale(body) * body.mass)
	if lift != 0.0:
		body.apply_central_force(-gravity_acceleration * lift * body.mass)


func _wind_scale(body: RigidBody3D) -> float:
	if not wind_taper:
		return 1.0
	var box := _box_size()
	var axis := wind_acceleration.normalized()
	var reach := absf(axis.x) * box.x + absf(axis.y) * box.y + absf(axis.z) * box.z
	if reach <= 0.0:
		return 1.0
	var progress := (to_local(body.global_position).dot(axis) + reach * 0.5) / reach
	return 1.0 - clampf(progress, 0.0, 1.0)


func _box_size() -> Vector3:
	for child in get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D:
			return (child.shape as BoxShape3D).size
	return Vector3.ONE


func _on_body_entered(body: Node3D) -> void:
	if body is Ball:
		(body as Ball).enter_zone(self)
	elif body is RigidBody3D:
		_rigid_bodies[body] = body.get_node_or_null("GravityBody")
		set_physics_process(true)


func _on_body_exited(body: Node3D) -> void:
	if body is Ball:
		(body as Ball).exit_zone(self)
	elif body is RigidBody3D:
		_rigid_bodies.erase(body)
		set_physics_process(not _rigid_bodies.is_empty())
