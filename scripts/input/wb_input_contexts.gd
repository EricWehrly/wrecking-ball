class_name WbInputContexts
extends RefCounted
## Stable ids of the game's GUIDE contexts (keys of the saved bindings document) and the one place that
## lists the schemes that build them.

const GAMEPLAY := &"gameplay"
const MENU := &"menu"
const SWING := &"swing"

## Higher wins when two enabled contexts bind the same input.
const MENU_PRIORITY := 20
const SWING_PRIORITY := 5
const GAMEPLAY_PRIORITY := 0


static func register_builders() -> void:
	InputContexts.add_builder(GameplayInputScheme.setup)
	InputContexts.add_builder(MenuInputScheme.setup)
	InputContexts.add_builder(SwingInputScheme.setup)
