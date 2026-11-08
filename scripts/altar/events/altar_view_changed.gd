class_name AltarViewChanged
extends RefCounted
## Presenter output: a fresh snapshot for the UI to render.

var view: AltarViewModel


func _init(p_view: AltarViewModel) -> void:
	view = p_view
