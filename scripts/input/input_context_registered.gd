class_name InputContextRegistered
extends RefCounted
## EventBus, raised by `InputContexts.register` before the owner enables the context. GUIDE reads
## its remapping config when a context is enabled, so `InputBindings` must have applied any saved
## rebinds for it by then.

var context_id: StringName


func _init(p_context_id: StringName) -> void:
	context_id = p_context_id
