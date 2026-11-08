class_name MenuInputScheme
extends RefCounted
## The toolkit's default menu input (`MenuInputDefaults`): `menu_toggle` (Esc / Start) and
## `menu_close` (Esc / B). Enabled for the whole run; `MenuIntentResolver` turns a press into
## "close the newest open interface, else open the pause menu". Also holds `build_menu_toggle`
## (B / Y): always on so the key that opens the build menu is the one that closes it.

const CATEGORY := "Menu"

static var toggle_action: GUIDEAction
static var close_action: GUIDEAction
static var build_menu_toggle_action: GUIDEAction

static var _context: GUIDEMappingContext


static func setup() -> GUIDEMappingContext:
	if _context != null:
		return _context
	toggle_action = InputActionFactory.make("menu_toggle", GUIDEAction.GUIDEActionValueType.BOOL, false)
	toggle_action.display_category = CATEGORY
	close_action = InputActionFactory.make("menu_close", GUIDEAction.GUIDEActionValueType.BOOL, false)
	close_action.display_category = CATEGORY
	build_menu_toggle_action = InputActionFactory.make("build_menu_toggle", GUIDEAction.GUIDEActionValueType.BOOL, false)
	build_menu_toggle_action.display_category = CATEGORY
	_context = MenuInputDefaults.build_context(toggle_action, close_action)
	_context.mappings.append(InputMappingBuilder.mapping(build_menu_toggle_action, [
		InputMappingBuilder.pressed(InputMappingBuilder.key(KEY_B)),
		InputMappingBuilder.pressed(InputMappingBuilder.pad_button(JOY_BUTTON_Y)),
	]))
	_context.display_name = "Menu"
	InputContexts.register(BogInputContexts.MENU, _context)
	return _context


static func enable() -> void:
	GUIDE.enable_mapping_context(setup(), false, BogInputContexts.MENU_PRIORITY)
