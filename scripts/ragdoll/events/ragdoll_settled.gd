class_name RagdollSettled
extends RefCounted
## `rig` fell asleep `seconds` after it was activated.

var rig: RagdollRig
var seconds: float


func _init(p_rig: RagdollRig, p_seconds: float) -> void:
	rig = p_rig
	seconds = p_seconds
