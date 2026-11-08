class_name DevReadout
extends UiPanel
## Monospace multi-line readout on a dark panel, for dev and debug text. Set `text`.

@onready var _label: Label = $Text

var text: String:
	get:
		return _label.text
	set(value):
		_label.text = value
