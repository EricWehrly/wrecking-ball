class_name InputRebindRequested
extends RefCounted
## EventBus, raised by a rebinding UI: the player captured `input` for one binding slot (the Nth
## input of an action in a registered context). `InputBindings` applies it, swapping with whatever
## slot in the same context already held that input.

var context_id: StringName
var action_name: StringName
var slot: int
var input: GUIDEInput


func _init(p_context_id: StringName, p_action_name: StringName, p_slot: int, p_input: GUIDEInput) -> void:
	context_id = p_context_id
	action_name = p_action_name
	slot = p_slot
	input = p_input
