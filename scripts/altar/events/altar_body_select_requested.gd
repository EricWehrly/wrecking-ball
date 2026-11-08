class_name AltarBodySelectRequested
extends RefCounted
## UI intent: edit this gun body's preferences.

var body_id: StringName


func _init(p_body_id: StringName) -> void:
	body_id = p_body_id
