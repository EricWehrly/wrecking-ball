class_name DimensionUnlocked
extends RefCounted
## EventBus: a dimension joined the stack.

var dimension_id: StringName
var lock_id: StringName
var signature: String
## Locks removed from the pool because they shared `signature`.
var eliminated_lock_ids: Array[StringName]


func _init(p_dimension_id: StringName, p_lock_id: StringName, p_signature: String,
		p_eliminated_lock_ids: Array[StringName]) -> void:
	dimension_id = p_dimension_id
	lock_id = p_lock_id
	signature = p_signature
	eliminated_lock_ids = p_eliminated_lock_ids
