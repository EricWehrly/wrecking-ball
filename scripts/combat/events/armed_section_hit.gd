class_name ArmedSectionHit
extends RefCounted
## EventBus: the spiked section of `raft` swept into `target` (a RaftFrame or a RaftWalker) at
## `point`, `speed` m/s faster than it.

var raft: RaftFrame
var target: Node3D
var point: Vector3
var speed: float


func _init(p_raft: RaftFrame, p_target: Node3D, p_point: Vector3, p_speed: float) -> void:
	raft = p_raft
	target = p_target
	point = p_point
	speed = p_speed
