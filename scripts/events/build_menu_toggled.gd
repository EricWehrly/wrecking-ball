class_name BuildMenuToggled
extends RefCounted
## EventBus: the build menu opened or closed. Raised by BogInput after it swapped input contexts;
## the camera rig answers by blending to or from the inside-the-ball shot.

var open: bool


func _init(p_open: bool) -> void:
	open = p_open
