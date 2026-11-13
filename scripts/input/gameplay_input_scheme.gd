class_name GameplayInputScheme
extends RefCounted
## The GUIDE context for walking the raft: move, camera look, jump, dodge (Shift / B), parry (right mouse / X), the footwork toggle (Ctrl / left stick click: roll
## the ball or walk across it) and reset (placeholder). Built once (`setup()` is idempotent), registered under
## `WbInputContexts.GAMEPLAY`, enabled by `WbInput`. The readers below are the only way the rest
## of the game asks "what is the player doing".
##
## The right stick belongs to the chain hand (`SwingInputScheme`); the pad turns the camera with
## the shoulder buttons.
##
## Look is two actions because the two sources mean different things: the mouse reports a distance
## moved this frame (degrees per pixel), a stick or Q/E reports a rate (degrees per second).

const CATEGORY := "Gameplay"
const MOVE_DEADZONE := 0.2
## Stick deflection past the deadzone is raised to this power: small deflections walk slowly.
const MOVE_RESPONSE_EXPONENT := 1.8

static var move_action: GUIDEAction
static var look_mouse_action: GUIDEAction
static var look_rate_action: GUIDEAction
static var jump_action: GUIDEAction
static var dodge_action: GUIDEAction
static var parry_action: GUIDEAction
static var footwork_action: GUIDEAction
static var reset_action: GUIDEAction

static var _context: GUIDEMappingContext


static func setup() -> GUIDEMappingContext:
	if _context != null:
		return _context

	move_action = _make("move", GUIDEAction.GUIDEActionValueType.AXIS_2D)
	look_mouse_action = _make("look_mouse", GUIDEAction.GUIDEActionValueType.AXIS_2D)
	look_mouse_action.is_remappable = false
	look_rate_action = _make("look_rate", GUIDEAction.GUIDEActionValueType.AXIS_2D)
	jump_action = _make("jump", GUIDEAction.GUIDEActionValueType.BOOL)
	dodge_action = _make("dodge", GUIDEAction.GUIDEActionValueType.BOOL)
	parry_action = _make("parry", GUIDEAction.GUIDEActionValueType.BOOL)
	footwork_action = _make("footwork", GUIDEAction.GUIDEActionValueType.BOOL)
	reset_action = _make("reset", GUIDEAction.GUIDEActionValueType.BOOL)

	_context = GUIDEMappingContext.new()
	_context.display_name = "Gameplay"
	_context.mappings = [
		InputMappingBuilder.mapping(move_action, _move_inputs()),
		InputMappingBuilder.mapping(look_mouse_action, [InputMappingBuilder.continuous(GUIDEInputMouseAxis2D.new())]),
		InputMappingBuilder.mapping(look_rate_action, _look_rate_inputs()),
		InputMappingBuilder.mapping(jump_action, _pressed_pair(KEY_SPACE, JOY_BUTTON_A)),
		InputMappingBuilder.mapping(dodge_action, _pressed_pair(KEY_SHIFT, JOY_BUTTON_B)),
		InputMappingBuilder.mapping(parry_action, _parry_inputs()),
		InputMappingBuilder.mapping(footwork_action, _pressed_pair(KEY_CTRL, JOY_BUTTON_LEFT_STICK)),
		InputMappingBuilder.mapping(reset_action, _pressed_pair(KEY_R, JOY_BUTTON_BACK)),
	] as Array[GUIDEActionMapping]
	InputContexts.register(WbInputContexts.GAMEPLAY, _context)
	return _context


static func enable() -> void:
	GUIDE.enable_mapping_context(setup(), false, WbInputContexts.GAMEPLAY_PRIORITY)


static func disable() -> void:
	GUIDE.disable_mapping_context(setup())


static func is_enabled() -> bool:
	return GUIDE.is_mapping_context_enabled(setup())


## The player's drive intent: x right, z toward the camera (so forward is -z). Radial deadzone,
## then the live range rescaled to 0..1 and curved by `MOVE_RESPONSE_EXPONENT`; a diagonal on keys
## is clamped to unit length.
static func movement() -> Vector3:
	setup()
	var shaped := shape_movement(move_action.value_axis_2d)
	return Vector3(shaped.x, 0.0, shaped.y)


static func shape_movement(raw: Vector2) -> Vector2:
	if raw.length() < MOVE_DEADZONE:
		return Vector2.ZERO
	var scaled_length := clampf((raw.length() - MOVE_DEADZONE) / (1.0 - MOVE_DEADZONE), 0.0, 1.0)
	return raw.normalized() * pow(scaled_length, MOVE_RESPONSE_EXPONENT)


## Pixels moved by the mouse since the last frame.
static func look_mouse() -> Vector2:
	setup()
	return look_mouse_action.value_axis_2d


## Stick (or Q/E) deflection, -1..1 per axis; y positive is "look down".
static func look_rate() -> Vector2:
	setup()
	return look_rate_action.value_axis_2d




static func _make(action_name: String, value_type: GUIDEAction.GUIDEActionValueType) -> GUIDEAction:
	var action := InputActionFactory.make(action_name, value_type, false)
	action.display_category = CATEGORY
	return action


static func _move_inputs() -> Array[GUIDEInputMapping]:
	return [
		InputMappingBuilder.key_direction(KEY_W, Vector2i(0, -1)),
		InputMappingBuilder.key_direction(KEY_S, Vector2i(0, 1)),
		InputMappingBuilder.key_direction(KEY_A, Vector2i(-1, 0)),
		InputMappingBuilder.key_direction(KEY_D, Vector2i(1, 0)),
		InputMappingBuilder.continuous(InputMappingBuilder.pad_stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)),
	]


static func _look_rate_inputs() -> Array[GUIDEInputMapping]:
	return [
		InputMappingBuilder.button_direction(JOY_BUTTON_LEFT_SHOULDER, Vector2i(-1, 0)),
		InputMappingBuilder.button_direction(JOY_BUTTON_RIGHT_SHOULDER, Vector2i(1, 0)),
		InputMappingBuilder.key_direction(KEY_Q, Vector2i(-1, 0)),
		InputMappingBuilder.key_direction(KEY_E, Vector2i(1, 0)),
	]


static func _parry_inputs() -> Array[GUIDEInputMapping]:
	var right_button := GUIDEInputMouseButton.new()
	right_button.button = MOUSE_BUTTON_RIGHT
	return [
		InputMappingBuilder.pressed(right_button),
		InputMappingBuilder.pressed(InputMappingBuilder.pad_button(JOY_BUTTON_X)),
	]


static func _pressed_pair(code: Key, button: JoyButton) -> Array[GUIDEInputMapping]:
	return [
		InputMappingBuilder.pressed(InputMappingBuilder.key(code)),
		InputMappingBuilder.pressed(InputMappingBuilder.pad_button(button)),
	]
