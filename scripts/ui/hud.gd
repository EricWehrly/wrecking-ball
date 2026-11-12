extends Control
## HUD readouts. Today: frame rate.

@onready var fps_label: HudReadout = %FPSReadout


func _process(_delta: float) -> void:
	fps_label.text = "FPS: %d" % Engine.get_frames_per_second()
