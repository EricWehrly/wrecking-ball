class_name RoomCleared
extends RefCounted
## EventBus: every enemy in room `index` is out; its gate is opening.

var index: int


func _init(p_index: int) -> void:
	index = p_index
