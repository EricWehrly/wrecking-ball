class_name SwingInputScheme
extends RefCounted
## The GUIDE context for the chain hand: mouse motion moves the hand across the raft's tangent
## plane (pixels this frame), left click advances the swing (spin, then launch). Enabled by the
## scene that owns a `WreckingRig`; above gameplay so its mouse axis is the hand's, not the camera's.

const CATEGORY := "Swing"

static var hand_action: GUIDEAction
static var swing_action: GUIDEAction

static var _context: GUIDEMappingContext


static func setup() -> GUIDEMappingContext:
	if _context != null:
		return _context
	hand_action = InputActionFactory.make("hand", GUIDEAction.GUIDEActionValueType.AXIS_2D, false)
	hand_action.is_remappable = false
	hand_action.display_category = CATEGORY
	swing_action = InputActionFactory.make("swing", GUIDEAction.GUIDEActionValueType.BOOL, false)
	swing_action.display_category = CATEGORY

	var left_button := GUIDEInputMouseButton.new()
	left_button.button = MOUSE_BUTTON_LEFT
	_context = GUIDEMappingContext.new()
	_context.display_name = "Swing"
	_context.mappings = [
		InputMappingBuilder.mapping(hand_action, [InputMappingBuilder.continuous(GUIDEInputMouseAxis2D.new())]),
		InputMappingBuilder.mapping(swing_action, [InputMappingBuilder.pressed(left_button)]),
	] as Array[GUIDEActionMapping]
	InputContexts.register(BogInputContexts.SWING, _context)
	return _context


static func enable() -> void:
	GUIDE.enable_mapping_context(setup(), false, BogInputContexts.SWING_PRIORITY)


static func disable() -> void:
	GUIDE.disable_mapping_context(setup())


## Pixels the mouse moved since the last frame (y positive = toward the player on the desk).
static func hand_motion() -> Vector2:
	setup()
	return hand_action.value_axis_2d
