class_name AltarUnlockAllRequested
extends RefCounted
## UI intent: debug shortcut. Unlock every component, or lock all but the starter dimension's.

var unlock: bool


func _init(p_unlock: bool) -> void:
	unlock = p_unlock
