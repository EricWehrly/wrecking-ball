class_name SwingInputScheme
extends RefCounted
## The GUIDE context for the chain and ball (docs/SWING_CONTROLS.md). Mouse: motion moves the chain
## hand across the raft's tangent plane (pixels this frame), left click is accelerate (hold), right
## click is lock (tap) and brake (hold), the wheel pays the chain out and in. Pad: RT accelerate,
## LT lock and brake, RB / LB extend and retract the chain (a hold repeats). What the buttons mean
## to the ball is `SwingControls`. Enabled by the scene that owns a `WreckingRig`; above gameplay so
## the mouse axis is the hand's, not the camera's.
##
## The right stick no longer places the hand: it turns the camera (`GameplayInputScheme`).

const CATEGORY := "Swing"
const CHAIN_PULSE_DELAY_SECONDS := 0.25
const CHAIN_PULSE_INTERVAL_SECONDS := 0.08

static var hand_action: GUIDEAction
static var accelerate_action: GUIDEAction
static var lock_action: GUIDEAction
static var chain_extend_action: GUIDEAction
static var chain_retract_action: GUIDEAction

static var _context: GUIDEMappingContext


static func setup() -> GUIDEMappingContext:
	if _context != null:
		return _context
	hand_action = InputActionFactory.make("hand", GUIDEAction.GUIDEActionValueType.AXIS_2D, false)
	hand_action.is_remappable = false
	hand_action.display_category = CATEGORY
	accelerate_action = _make("accelerate")
	lock_action = _make("lock")
	chain_extend_action = _make("chain_extend")
	chain_retract_action = _make("chain_retract")

	_context = GUIDEMappingContext.new()
	_context.display_name = "Swing"
	_context.mappings = [
		InputMappingBuilder.mapping(hand_action, [InputMappingBuilder.continuous(GUIDEInputMouseAxis2D.new())]),
		InputMappingBuilder.mapping(accelerate_action, [
			InputMappingBuilder.continuous(InputMappingBuilder.mouse_button(MOUSE_BUTTON_LEFT)),
			InputMappingBuilder.continuous(InputMappingBuilder.pad_axis(JOY_AXIS_TRIGGER_RIGHT)),
		] as Array[GUIDEInputMapping]),
		InputMappingBuilder.mapping(lock_action, [
			InputMappingBuilder.continuous(InputMappingBuilder.mouse_button(MOUSE_BUTTON_RIGHT)),
			InputMappingBuilder.continuous(InputMappingBuilder.pad_axis(JOY_AXIS_TRIGGER_LEFT)),
		] as Array[GUIDEInputMapping]),
		InputMappingBuilder.mapping(chain_extend_action, _chain_inputs(MOUSE_BUTTON_WHEEL_UP, JOY_BUTTON_RIGHT_SHOULDER)),
		InputMappingBuilder.mapping(chain_retract_action, _chain_inputs(MOUSE_BUTTON_WHEEL_DOWN, JOY_BUTTON_LEFT_SHOULDER)),
	] as Array[GUIDEActionMapping]
	InputContexts.register(WbInputContexts.SWING, _context)
	return _context


static func enable() -> void:
	GUIDE.enable_mapping_context(setup(), false, WbInputContexts.SWING_PRIORITY)


static func disable() -> void:
	GUIDE.disable_mapping_context(setup())


## Pixels the mouse moved since the last frame (y positive = toward the player on the desk).
static func hand_motion() -> Vector2:
	setup()
	return hand_action.value_axis_2d


static func accelerate_held() -> bool:
	setup()
	return accelerate_action.value_bool


static func lock_held() -> bool:
	setup()
	return lock_action.value_bool


static func _make(action_name: String) -> GUIDEAction:
	var action := InputActionFactory.make(action_name, GUIDEAction.GUIDEActionValueType.BOOL, false)
	action.display_category = CATEGORY
	return action


## A wheel notch is one press; a held bumper repeats.
static func _chain_inputs(wheel: MouseButton, bumper: JoyButton) -> Array[GUIDEInputMapping]:
	return [
		InputMappingBuilder.pressed(InputMappingBuilder.mouse_button(wheel)),
		InputMappingBuilder.pulsed(InputMappingBuilder.pad_button(bumper), CHAIN_PULSE_DELAY_SECONDS, CHAIN_PULSE_INTERVAL_SECONDS),
	]
