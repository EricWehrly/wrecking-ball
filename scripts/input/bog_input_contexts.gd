class_name BogInputContexts
extends RefCounted
## Stable ids of bog's GUIDE contexts (keys of the saved bindings document) and the one place that
## lists the schemes that build them.

const GAMEPLAY := &"gameplay"
const BUILD_MENU := &"build_menu"
const MENU := &"menu"
const SWING := &"swing"

## Higher wins when two enabled contexts bind the same input.
const MENU_PRIORITY := 20
const BUILD_MENU_PRIORITY := 10
const SWING_PRIORITY := 5
const GAMEPLAY_PRIORITY := 0


static func register_builders() -> void:
	InputContexts.add_builder(GameplayInputScheme.setup)
	InputContexts.add_builder(BuildMenuInputScheme.setup)
	InputContexts.add_builder(MenuInputScheme.setup)
	InputContexts.add_builder(SwingInputScheme.setup)
