class_name AltarRerankRequested
extends RefCounted
## UI intent: change one chain entry. PROMOTE moves toward rank 1 by `amount`
## (negative demotes); SET_POSITION uses `amount` as the target rank; INSERT adds
## the entry at rank `amount` (0 appends); REMOVE ignores `amount`.

enum Op { PROMOTE, SET_POSITION, INSERT, REMOVE }

var slot_index: int
var component_id: StringName
var op: Op
var amount: int


func _init(p_slot_index: int, p_component_id: StringName, p_op: Op, p_amount: int = 0) -> void:
	slot_index = p_slot_index
	component_id = p_component_id
	op = p_op
	amount = p_amount
