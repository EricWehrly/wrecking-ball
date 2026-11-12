class_name RagdollSpikeBall
extends RigidBody3D
## The ragdoll spike's push body: a plain sphere that feels its own gravity frame (so the tilted
## arena pulls it the same way it pulls the dolls) and rolls along `drive`, a world-space direction
## of length 0..1. Dev only; it stands in for a player body so the spike can plough through piles.

const DRIVE_ACCELERATION := 20.0
const MAX_DRIVE_SPEED := 15.0

@export var radius: float = 0.5

## World-space push direction, length 0..1, flattened onto the plane perpendicular to gravity.
var drive := Vector3.ZERO
var gravity_state := GravityState.new()


static func create(p_radius: float = 0.5, p_mass: float = 1.0) -> RagdollSpikeBall:
	var ball := RagdollSpikeBall.new()
	ball.radius = p_radius
	ball.mass = p_mass
	return ball


func _ready() -> void:
	gravity_scale = 0.0
	can_sleep = false
	var shape_node := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	shape_node.shape = sphere
	add_child(shape_node)
	var mesh_node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh_node.mesh = mesh
	add_child(mesh_node)


func _physics_process(delta: float) -> void:
	var time := Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)
	var frame := gravity_state.advance(global_position, time, delta)
	apply_central_force(frame.acceleration() * mass)
	var push := frame.horizontal(drive)
	if push.length_squared() > 1e-6 and frame.horizontal(linear_velocity).length() < MAX_DRIVE_SPEED:
		apply_central_force(push.limit_length(1.0) * DRIVE_ACCELERATION * mass)


func set_gravity_override(frame: GravityFrame, transition_seconds: float = -1.0) -> void:
	gravity_state.set_override(frame, transition_seconds)
