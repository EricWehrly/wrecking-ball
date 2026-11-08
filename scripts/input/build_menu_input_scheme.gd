class_name BuildMenuInputScheme
extends RefCounted
## Stub context for the build menu (the camera sits inside the ball while the player moves guns on
## its web). Enabled with gameplay disabled while the menu is up (`BogInput.set_build_menu_open`).
## Opening and closing is `build_menu_toggle` in the always-on menu context (`MenuInputScheme`):
## the same action mapped in two contexts re-fires for a key still held when the contexts swap.
## Navigate and confirm are placeholders until the menu exists.

const CATEGORY := "Build Menu"

static var navigate_action: GUIDEAction
static var confirm_action: GUIDEAction

static var _context: GUIDEMappingContext


static func setup() -> GUIDEMappingContext:
	if _context != null:
		return _context

	navigate_action = InputActionFactory.make("build_menu_navigate", GUIDEAction.GUIDEActionValueType.AXIS_2D, false)
	navigate_action.display_category = CATEGORY
	confirm_action = InputActionFactory.make("build_menu_confirm", GUIDEAction.GUIDEActionValueType.BOOL, false)
	confirm_action.display_category = CATEGORY

	_context = GUIDEMappingContext.new()
	_context.display_name = "Build Menu"
	_context.mappings = [
		InputMappingBuilder.mapping(navigate_action, [
			InputMappingBuilder.key_direction(KEY_UP, Vector2i(0, -1)),
			InputMappingBuilder.key_direction(KEY_DOWN, Vector2i(0, 1)),
			InputMappingBuilder.key_direction(KEY_LEFT, Vector2i(-1, 0)),
			InputMappingBuilder.key_direction(KEY_RIGHT, Vector2i(1, 0)),
			InputMappingBuilder.continuous(InputMappingBuilder.pad_stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)),
		]),
		InputMappingBuilder.mapping(confirm_action, [
			InputMappingBuilder.pressed(InputMappingBuilder.key(KEY_ENTER)),
			InputMappingBuilder.pressed(InputMappingBuilder.pad_button(JOY_BUTTON_A)),
		]),
	] as Array[GUIDEActionMapping]
	InputContexts.register(BogInputContexts.BUILD_MENU, _context)
	return _context


static func enable() -> void:
	GUIDE.enable_mapping_context(setup(), false, BogInputContexts.BUILD_MENU_PRIORITY)


static func disable() -> void:
	GUIDE.disable_mapping_context(setup())
