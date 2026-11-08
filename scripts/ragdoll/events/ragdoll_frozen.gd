class_name RagdollFrozen
extends RefCounted
## `rig` was converted to a frozen pose (`mode` is a RagdollConfig.FreezeMode) and costs the physics world little or nothing.

var rig: RagdollRig
var mode: RagdollConfig.FreezeMode


func _init(p_rig: RagdollRig, p_mode: RagdollConfig.FreezeMode) -> void:
	rig = p_rig
	mode = p_mode
