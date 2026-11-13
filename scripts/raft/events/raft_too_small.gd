class_name RaftTooSmall
extends RefCounted
## EventBus: `raft` has lost so many links that its shell can no longer hold a rider (`radius` is below `minimum_radius`). Raised once per raft.

var raft: RaftFrame
var radius: float
var minimum_radius: float


func _init(p_raft: RaftFrame, p_radius: float, p_minimum_radius: float) -> void:
	raft = p_raft
	radius = p_radius
	minimum_radius = p_minimum_radius
