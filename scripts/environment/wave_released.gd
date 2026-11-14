class_name WaveReleased
extends RefCounted
## EventBus: a wave machine (`source`) at `origin` sent a wave front off along `direction`.

var source: Node3D
var origin: Vector3
var direction: Vector3


func _init(p_source: Node3D, p_origin: Vector3, p_direction: Vector3) -> void:
	source = p_source
	origin = p_origin
	direction = p_direction
