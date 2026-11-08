class_name ControlSchemeChanged
extends RefCounted
## EventBus: the active ControlScheme (ball tuning) was replaced. Edits to fields of the same
## scheme object do not raise this; whoever edits calls InputManager.notify_scheme_edited().

var scheme: ControlScheme


func _init(p_scheme: ControlScheme) -> void:
	scheme = p_scheme
