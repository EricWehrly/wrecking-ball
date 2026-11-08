class_name InputActionFactory
extends RefCounted
## The one sanctioned way to construct a GUIDEAction. `is_dev` has no default so a caller must decide
## whether the player may rebind the action. `test_input_action_factory.gd` fails when any other
## script under `scripts/` calls `GUIDEAction.new()`.
##
## `block_lower_priority_actions` is off for every action: GUIDE's default (true) lets a triggered
## action starve every lower-priority action sharing one of its keys, including across contexts
## (docs/input_systems.md in the toolkit, "Known GUIDE defect").

const DEV_ONLY_META := &"dev_only"


static func make(action_name: String, value_type: GUIDEAction.GUIDEActionValueType, is_dev: bool) -> GUIDEAction:
	var action := GUIDEAction.new()
	action.name = action_name
	action.action_value_type = value_type
	action.set_meta(DEV_ONLY_META, is_dev)
	action.is_remappable = not is_dev
	action.block_lower_priority_actions = false
	return action


static func is_dev_action(action: GUIDEAction) -> bool:
	return bool(action.get_meta(DEV_ONLY_META, false))
