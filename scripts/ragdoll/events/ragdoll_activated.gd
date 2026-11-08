class_name RagdollActivated
extends RefCounted
## `rig` was just placed in the scene and its limbs are awake.

var rig: RagdollRig


func _init(p_rig: RagdollRig) -> void:
	rig = p_rig
