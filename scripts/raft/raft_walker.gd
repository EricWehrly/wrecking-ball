class_name RaftWalker
extends Node3D
## A kinematic body that walks on a `RaftFrame`'s shell: a surface direction plus a height, moved
## along the tangent plane at its feet and re-stood upright on the local radial up every tick.
## Walk intent is camera-relative (the camera hands over its drive basis through
## `set_camera_basis`, as the `OrbitShotDriver` does for its target).

@export var walk_speed := 4.0
## Turn rate of the body toward the camera's forward, per second.
@export var face_rate := 10.0

var raft: RaftFrame
var height := 0.0

var _camera_basis := Basis.IDENTITY
var _facing := Vector3.FORWARD


func place_on(new_raft: RaftFrame, surface_direction: Vector3, forward: Vector3) -> void:
	raft = new_raft
	global_position = raft.center() + surface_direction.normalized() * (raft.radius + height)
	_facing = RaftFrame.tangent(forward, up())
	global_basis = RaftFrame.upright_basis(up(), _facing)


func up() -> Vector3:
	if raft == null:
		return Vector3.UP
	return raft.up_at(global_position)


## Forward on the tangent plane (where the body faces).
func facing() -> Vector3:
	return _facing


func right() -> Vector3:
	return _facing.cross(up()).normalized()


## For the orbit camera: the walker's "gravity" points at the raft centre.
func gravity_frame() -> GravityFrame:
	return GravityFrame.new(-up(), 0.0)


func set_camera_basis(camera_basis: Basis) -> void:
	_camera_basis = camera_basis


## `intent`: x right, z toward the camera (forward is -z), length up to 1.
func walk(intent: Vector3, delta: float) -> void:
	if raft == null:
		return
	var up_now := up()
	var camera_forward := RaftFrame.tangent(-_camera_basis.z, up_now)
	var camera_right := RaftFrame.tangent(_camera_basis.x, up_now)
	var step := (camera_right * intent.x - camera_forward * intent.z) * walk_speed * delta
	global_position = raft.surface_point(global_position + step, height)
	var new_up := up()
	if camera_forward != Vector3.ZERO:
		var target_facing := RaftFrame.tangent(camera_forward, new_up)
		_facing = RaftFrame.tangent(_facing.lerp(target_facing, clampf(face_rate * delta, 0.0, 1.0)), new_up)
	else:
		_facing = RaftFrame.tangent(_facing, new_up)
	if _facing == Vector3.ZERO:
		_facing = RaftFrame.tangent(Vector3.FORWARD, new_up)
	global_basis = RaftFrame.upright_basis(new_up, _facing)
