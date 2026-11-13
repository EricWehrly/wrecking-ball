class_name RaftShaken
extends RefCounted
## EventBus: a blow of `impulse` landed on `raft` at `point`, shaking everyone on it.

var raft: RaftFrame
var point: Vector3
var impulse: float


func _init(p_raft: RaftFrame, p_point: Vector3, p_impulse: float) -> void:
	raft = p_raft
	point = p_point
	impulse = p_impulse
