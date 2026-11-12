class_name OrbitTestTarget
extends Node3D
## A stand-in camera target for the orbit tests: a node with a gravity frame (`GravityState`, so
## overrides blend over time like a real body's) and the drive basis the orbit hands it, turned into
## camera-relative input the way a player body would.

var gravity_state := GravityState.new()
var _camera_basis := Basis.IDENTITY


func _physics_process(delta: float) -> void:
	var time := Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)
	gravity_state.advance(global_position, time, delta)


func gravity_frame() -> GravityFrame:
	return gravity_state.current


func set_gravity_override(frame: GravityFrame, transition_seconds: float = -1.0) -> void:
	gravity_state.set_override(frame, transition_seconds)


func set_camera_basis(basis: Basis) -> void:
	_camera_basis = basis


## Camera-relative input flattened into the plane perpendicular to gravity's up, keeping its length.
func camera_relative_input(input: Vector3) -> Vector3:
	var frame := gravity_frame()
	var forward := frame.horizontal(-_camera_basis.z)
	if forward.length_squared() < 1e-6:
		forward = frame.horizontal(_camera_basis.y)
	forward = forward.normalized()
	var right := forward.cross(frame.up()).normalized()
	var world_input := frame.horizontal(right * input.x - forward * input.z)
	return world_input.normalized() * input.length()
