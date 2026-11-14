class_name LassoRope
extends Node3D
## A lasso's rope between its thrower's hand and its catch. Every `HAUL_SECONDS` the thrower hauls:
## the catch is pulled toward his hand (off its footing, maybe off its ball), and he takes a little
## of it back. He lets go when the ball hits him, when he leaves his feet or goes in, or after his
## archetype's `lasso_seconds`.

const HAUL_SECONDS := 0.6
## Share of a haul that comes back on the thrower (he braces for it).
const HAUL_RECOIL := 0.25
const CHEST_HEIGHT := 1.2

var thrower: RaftEnemy
var target: RaftWalker
var seconds_left := 0.0
var hauls := 0

var _haul_left := 0.0
var _line: MeshInstance3D


static func tie(p_thrower: RaftEnemy, p_target: RaftWalker) -> LassoRope:
	var rope := LassoRope.new()
	rope.name = "LassoRope"
	rope.thrower = p_thrower
	rope.target = p_target
	rope.seconds_left = p_thrower.archetype.lasso_seconds
	rope._haul_left = HAUL_SECONDS * 0.5
	rope.top_level = true
	p_thrower.add_child(rope)
	EventBus.emit(LassoCaught.new(p_thrower, p_target))
	return rope


func _enter_tree() -> void:
	EventBus.subscribe(BallHitFighter, _on_ball_hit)


func _exit_tree() -> void:
	EventBus.unsubscribe(BallHitFighter, _on_ball_hit)


func _ready() -> void:
	_build_line()
	_update_line()


func _physics_process(delta: float) -> void:
	tick(delta)


## One tick (public so tests can step it).
func tick(delta: float) -> void:
	if is_queued_for_deletion():
		return
	seconds_left -= delta
	if not is_instance_valid(thrower) or thrower.is_out() or thrower.airborne or not is_instance_valid(target) or not target.is_in_bout() or seconds_left <= 0.0:
		drop()
		return
	_haul_left -= delta
	if _haul_left <= 0.0:
		_haul_left = HAUL_SECONDS
		_haul()
	_update_line()


func drop() -> void:
	if is_queued_for_deletion():
		return
	EventBus.emit(LassoDropped.new(thrower if is_instance_valid(thrower) else null, target if is_instance_valid(target) else null))
	queue_free()


func _haul() -> void:
	hauls += 1
	var toward := thrower.off_hand_position() - (target.global_position + target.up() * CHEST_HEIGHT)
	if toward.length_squared() < 1e-6:
		return
	var pull := toward.normalized() * thrower.archetype.lasso_haul
	target.push(pull / target.mass())
	thrower.push(-pull * HAUL_RECOIL / thrower.mass())


func _on_ball_hit(event: BallHitFighter) -> void:
	if event.enemy == thrower:
		drop()


func _build_line() -> void:
	_line = MeshInstance3D.new()
	_line.name = "Line"
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.015
	mesh.bottom_radius = 0.015
	mesh.height = 1.0
	mesh.radial_segments = 5
	_line.mesh = mesh
	var hemp := StandardMaterial3D.new()
	hemp.albedo_color = Color(0.6, 0.5, 0.33)
	hemp.roughness = 0.9
	_line.material_override = hemp
	add_child(_line)


func _update_line() -> void:
	if _line == null or not is_instance_valid(thrower) or not is_instance_valid(target):
		return
	var from := thrower.off_hand_position()
	var to := target.global_position + target.up() * CHEST_HEIGHT
	var along := to - from
	var length := maxf(along.length(), 0.01)
	var y_axis := along / length
	var x_axis := y_axis.cross(Vector3.UP if absf(y_axis.y) < 0.95 else Vector3.RIGHT).normalized()
	global_transform = Transform3D(Basis(x_axis, y_axis * length, x_axis.cross(y_axis)), (from + to) * 0.5)
