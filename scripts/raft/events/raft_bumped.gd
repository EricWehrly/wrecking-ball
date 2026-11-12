class_name RaftBumped
extends RefCounted
## EventBus: rafts `a` and `b` knocked together at `closing_speed` (m/s).

var a: RaftFrame
var b: RaftFrame
var closing_speed: float


func _init(p_a: RaftFrame, p_b: RaftFrame, p_closing_speed: float) -> void:
	a = p_a
	b = p_b
	closing_speed = p_closing_speed
