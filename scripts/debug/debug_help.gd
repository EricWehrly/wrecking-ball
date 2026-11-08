extends Control
## The hub's key table, rendered from `DebugKeys.help_text()` so it can never drift from the registry.

@onready var _text: Label = %Text


func _ready() -> void:
	_text.text = DebugKeys.help_text()
