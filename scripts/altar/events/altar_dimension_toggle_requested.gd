class_name AltarDimensionToggleRequested
extends RefCounted
## UI intent: flip a dimension in or out of the simulated run, which changes the stock.

var dimension_id: StringName


func _init(p_dimension_id: StringName) -> void:
	dimension_id = p_dimension_id
