class_name WeaponHitRaft
extends RefCounted
## EventBus: A weapon came down on `raft` at `point`; `impulse` is strike speed times weapon mass (raft damage scales with it).

var raft: RaftFrame
var point: Vector3
var impulse: float


func _init(p_raft: RaftFrame, p_point: Vector3, p_impulse: float) -> void:
	raft = p_raft
	point = p_point
	impulse = p_impulse
