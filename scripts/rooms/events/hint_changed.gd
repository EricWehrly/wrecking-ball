class_name HintChanged
extends RefCounted
## EventBus: the on-screen hint is now `text` (empty hides it) for `seconds` (0 keeps it until the next).

var text: String
var seconds: float


func _init(p_text: String, p_seconds: float = 0.0) -> void:
	text = p_text
	seconds = p_seconds
