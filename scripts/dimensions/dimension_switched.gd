class_name DimensionSwitched
extends RefCounted
## EventBus: the active dimension changed.

enum Reason {
	PLAYER,
	RESET,
	UNLOCK,
	LOSS,
	VARIANT,
}

var from_id: StringName
var to_id: StringName
var reason: Reason


func _init(p_from_id: StringName, p_to_id: StringName, p_reason: Reason) -> void:
	from_id = p_from_id
	to_id = p_to_id
	reason = p_reason
