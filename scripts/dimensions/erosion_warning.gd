class_name ErosionWarning
extends RefCounted
## EventBus: a dimension's erosion crossed the warning threshold.

var dimension_id: StringName
## 0 = fully connected, 1 = lost.
var erosion: float


func _init(p_dimension_id: StringName, p_erosion: float) -> void:
	dimension_id = p_dimension_id
	erosion = p_erosion
