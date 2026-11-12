class_name SandboxOverlays
extends Node
## Opens one dev scene at a time over the current scene and closes it on the same key or Esc (`InterfaceStack`, which
## the GUIDE menu input already drives). While one is open gameplay input is off and the cursor is free,
## so typing into an overlay does not move the player. The cursor is `GameplayMouse`'s job: it sees `InterfaceStack`.

var control_host: Node
var world_host: Node

var _open_id: StringName = &""
var _instance: Node
var _gameplay_was_enabled: bool = false


func is_open() -> bool:
	return _instance != null


func open_id() -> StringName:
	return _open_id


func instance() -> Node:
	return _instance


## Same id closes; another id replaces.
func toggle(id: StringName, scene_path: String) -> void:
	var was_open := _open_id
	close()
	if was_open != id:
		open(id, scene_path)


func open(id: StringName, scene_path: String) -> void:
	close()
	var packed: PackedScene = load(scene_path)
	_instance = packed.instantiate()
	_open_id = id
	var host := control_host if _instance is Control else world_host
	host.add_child(_instance)
	_gameplay_was_enabled = GameplayInputScheme.is_enabled()
	GameplayInputScheme.disable()
	InterfaceStack.open(close)


func close() -> void:
	if _instance == null:
		return
	InterfaceStack.close(close)
	_instance.queue_free()
	_instance = null
	_open_id = &""
	if _gameplay_was_enabled:
		GameplayInputScheme.enable()
