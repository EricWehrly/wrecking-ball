class_name ThrownNet
extends Node3D
## A netter's cast: flies straight at where the target was, spinning open. Catching the target
## tangles it (`RaftWalker.tangle`, `NetTangled`); otherwise it drops away after `LIFETIME`.

const LIFETIME := 1.6
const CATCH_RADIUS := 0.9
const CHEST_HEIGHT := 1.2

var target: RaftWalker
var velocity := Vector3.ZERO
var tangle_seconds := 2.0
var tangle_slow := 0.4

var _age := 0.0
var _caught := false


func launch(from: Vector3, p_target: RaftWalker, speed: float, seconds: float, slow: float) -> void:
	target = p_target
	tangle_seconds = seconds
	tangle_slow = slow
	global_position = from
	var aim := target.global_position + target.up() * CHEST_HEIGHT
	velocity = (aim - from).normalized() * speed
	_build_visual()


func _physics_process(delta: float) -> void:
	_age += delta
	global_position += velocity * delta
	rotate_object_local(Vector3.UP, 9.0 * delta)
	if not _caught and target != null and is_instance_valid(target):
		var chest := target.global_position + target.up() * CHEST_HEIGHT
		if global_position.distance_to(chest) <= CATCH_RADIUS:
			_caught = true
			target.tangle(tangle_slow, tangle_seconds)
			EventBus.emit(NetTangled.new(target, tangle_seconds))
			queue_free()
			return
	if _age >= LIFETIME:
		queue_free()


func _build_visual() -> void:
	var disc := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.7
	mesh.bottom_radius = 0.7
	mesh.height = 0.02
	mesh.radial_segments = 16
	disc.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.62, 0.55, 0.4, 0.8)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	disc.material_override = material
	add_child(disc)
