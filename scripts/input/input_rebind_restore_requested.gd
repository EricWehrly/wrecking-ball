class_name InputRebindRestoreRequested
extends RefCounted
## EventBus, raised by a rebinding UI: put one binding slot back to its default. Handled like a
## rebind to the default input (a slot that took it meanwhile is swapped, not left sharing it).

var context_id: StringName
var action_name: StringName
var slot: int


func _init(p_context_id: StringName, p_action_name: StringName, p_slot: int) -> void:
	context_id = p_context_id
	action_name = p_action_name
	slot = p_slot
