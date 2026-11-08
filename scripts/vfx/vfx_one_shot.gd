class_name VfxOneShot
extends Node3D
## Base for fire-and-forget effects: ages in `_process`, calls `_animate`, frees itself at `lifetime`.

var lifetime := 2.0
var age := 0.0


func _init() -> void:
	# Effects are placed once and animated per render frame; interpolating them between physics
	# ticks would smear the spawn from the parent's origin to the hit point.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if is_queued_for_deletion():
		return
	age += delta
	_animate(delta, clampf(age / lifetime, 0.0, 1.0))
	if age >= lifetime:
		queue_free()


func _animate(_delta: float, _progress: float) -> void:
	pass


func place(parent: Node, at: Vector3, orientation: Basis = Basis.IDENTITY) -> void:
	parent.add_child(self)
	global_transform = Transform3D(orientation, at)
