class_name HubReturn
extends Node
## One of these in every world-style dev scene: `DebugKeys.RETURN_TO_HUB_KEY` returns to the hub.


func _unhandled_key_input(event: InputEvent) -> void:
	if DebugKeys.matches(event, DebugKeys.RETURN_TO_HUB_KEY):
		get_tree().change_scene_to_file(DebugKeys.HUB_SCENE)
