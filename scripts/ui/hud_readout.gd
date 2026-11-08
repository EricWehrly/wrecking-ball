class_name HudReadout
extends UiPanel
## Small panel for in-game HUD text. Add Labels (`HudLabel`, `HudHeaderLabel`) as children, or set `text`.

@onready var _label: Label = $Text

var text: String:
	get:
		return _label.text
	set(value):
		_label.text = value
