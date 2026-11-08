class_name RagdollReleased
extends RefCounted
## `rig` went back to the pool (or was freed); it is no longer in the scene.

var rig: RagdollRig


func _init(p_rig: RagdollRig) -> void:
	rig = p_rig
