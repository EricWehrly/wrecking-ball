class_name DimensionLost
extends RefCounted
## EventBus: a dimension left the stack.

enum Reason {
	DEATH,
	EROSION,
}

var dimension_id: StringName
var reason: Reason
var lives_remaining: int


func _init(p_dimension_id: StringName, p_reason: Reason, p_lives_remaining: int) -> void:
	dimension_id = p_dimension_id
	reason = p_reason
	lives_remaining = p_lives_remaining
