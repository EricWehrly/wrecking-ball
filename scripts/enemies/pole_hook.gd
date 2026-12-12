class_name PoleHook
extends Node3D
## A pole-hook set in someone else's ball. The hook point is pinned to that ball's surface (it rolls
## with it) and the pole is rigid: each tick the ball is pushed out or dragged in toward
## `LENGTH` from the holder's hands, and the holder's own ball takes the reaction by mass. He also
## twists the hooked ball to roll its top away from him, so its rider has to jog against it (the
## same blended footwork as a second rider). He lets go when the ball hits him, when he leaves his
## feet or goes in, when the ball is wrenched out past `SNAP_LENGTH`, or after his archetype's
## `hook_seconds`.

const LENGTH := 3.2
const SNAP_LENGTH := 4.4
## How fast the pole corrects the distance (1/s): the ball's drift is set toward closing the error.
const STIFFNESS := 8.0
## The twist: spin (rad/s) he works the hooked ball toward, and how hard (rad/s^2).
const TWIST_SPIN := 0.8
const TWIST_RATE := 1.6
const HANDS_HEIGHT := 1.2

var holder: RaftEnemy
var raft: RaftFrame
var seconds_left := 0.0

var _local_point := Vector3.ZERO
var _line: MeshInstance3D


static func set_in(p_holder: RaftEnemy, p_raft: RaftFrame, point: Vector3) -> PoleHook:
	var hook := PoleHook.new()
	hook.name = "PoleHook"
	hook.holder = p_holder
	hook.raft = p_raft
	hook.seconds_left = p_holder.archetype.hook_seconds
	hook._local_point = p_raft.global_transform.affine_inverse() * point
	hook.top_level = true
	p_holder.add_child(hook)
	EventBus.emit(HookSet.new(p_holder, p_raft))
	return hook


func _enter_tree() -> void:
	EventBus.subscribe(BallHitFighter, _on_ball_hit)


func _exit_tree() -> void:
	EventBus.unsubscribe(BallHitFighter, _on_ball_hit)


func _ready() -> void:
	_build_line()
	_update_line()


func _physics_process(delta: float) -> void:
	tick(delta)


## The hook point now, on the ball's surface.
func hook_point() -> Vector3:
	return raft.surface_point(raft.global_transform * _local_point)


func hands() -> Vector3:
	return holder.global_position + holder.up() * HANDS_HEIGHT


## One tick (public so tests can step it).
func tick(delta: float) -> void:
	if is_queued_for_deletion():
		return
	seconds_left -= delta
	if not is_instance_valid(holder) or holder.is_out() or holder.airborne or not is_instance_valid(raft) or seconds_left <= 0.0:
		release()
		return
	var point := hook_point()
	var along := point - hands()
	along.y = 0.0
	var distance := along.length()
	if distance > SNAP_LENGTH or distance < 1e-3:
		release()
		return
	var outward := along / distance
	var wanted_speed := (LENGTH - distance) * STIFFNESS
	var apart_speed := (raft.velocity - holder.home_raft.velocity).dot(outward)
	var change := outward * (wanted_speed - apart_speed)
	var total := raft.mass() + holder.home_raft.mass()
	raft.velocity += change * holder.home_raft.mass() / total
	holder.home_raft.velocity -= change * raft.mass() / total
	raft.drive_spin(raft.spin_for_travel(outward, TWIST_SPIN * raft.radius * RaftFrame.WATER_GRIP), TWIST_RATE, delta)
	_update_line()


func release() -> void:
	if is_queued_for_deletion():
		return
	EventBus.emit(HookReleased.new(holder if is_instance_valid(holder) else null, raft if is_instance_valid(raft) else null))
	queue_free()


func _on_ball_hit(event: BallHitFighter) -> void:
	if event.enemy == holder:
		release()


func _build_line() -> void:
	_line = MeshInstance3D.new()
	_line.name = "Pole"
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.025
	mesh.bottom_radius = 0.025
	mesh.height = 1.0
	mesh.radial_segments = 6
	_line.mesh = mesh
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.42, 0.3, 0.17)
	_line.material_override = wood
	add_child(_line)


func _update_line() -> void:
	if _line == null or not is_instance_valid(holder) or not is_instance_valid(raft):
		return
	var from := hands()
	var to := hook_point()
	var along := to - from
	var length := maxf(along.length(), 0.01)
	var y_axis := along / length
	var x_axis := y_axis.cross(Vector3.UP if absf(y_axis.y) < 0.95 else Vector3.RIGHT).normalized()
	global_transform = Transform3D(Basis(x_axis, y_axis * length, x_axis.cross(y_axis)), (from + to) * 0.5)
