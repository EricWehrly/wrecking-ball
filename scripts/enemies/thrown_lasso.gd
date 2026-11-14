class_name ThrownLasso
extends Node3D
## A laquearius's throw: a loop that flies at where the target was. Catching the target ties a
## rope from the thrower (`LassoRope.tie`); otherwise it drops away after `LIFETIME`.

const LIFETIME := 1.2
const CATCH_RADIUS := 0.8
const CHEST_HEIGHT := 1.2

var thrower: RaftEnemy
var target: RaftWalker
var velocity := Vector3.ZERO

var _age := 0.0


func launch(p_thrower: RaftEnemy, p_target: RaftWalker, speed: float) -> void:
	thrower = p_thrower
	target = p_target
	global_position = thrower.off_hand_position()
	velocity = (target.global_position + target.up() * CHEST_HEIGHT - global_position).normalized() * speed
	_build_visual()


func _physics_process(delta: float) -> void:
	tick(delta)


## One tick (public so tests can step it).
func tick(delta: float) -> void:
	if is_queued_for_deletion():
		return
	_age += delta
	global_position += velocity * delta
	if is_instance_valid(target) and is_instance_valid(thrower) and not thrower.is_out():
		if global_position.distance_to(target.global_position + target.up() * CHEST_HEIGHT) <= CATCH_RADIUS:
			thrower.hold_rope(LassoRope.tie(thrower, target))
			queue_free()
			return
	if _age >= LIFETIME:
		queue_free()


func _build_visual() -> void:
	var loop := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.42
	mesh.outer_radius = 0.46
	loop.mesh = mesh
	var hemp := StandardMaterial3D.new()
	hemp.albedo_color = Color(0.6, 0.5, 0.33)
	loop.material_override = hemp
	add_child(loop)
