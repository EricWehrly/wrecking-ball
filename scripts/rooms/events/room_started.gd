class_name RoomStarted
extends RefCounted
## EventBus: room `index` (0 is the empty arrival) is set up and the screen is coming back up.

var index: int


func _init(p_index: int) -> void:
	index = p_index
