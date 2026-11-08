class_name GameplayMouse
extends Node
## The one place that decides whether the mouse is captured for mouse look: captured while nothing is up,
## released while the game is paused, an interface is open (`InterfaceStack`, which overlays and the pause
## menu use) or a watched panel is visible. Re-evaluated every frame the answer changes and whenever the
## window gains focus, because a capture requested before the window is focused is downgraded by `MouseCapture`.

var requested_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE

var _watched: Array[Control] = []
var _last_wanted: Variant = null


func watch(panel: Control) -> void:
	_watched.append(panel)


func wants_capture() -> bool:
	if GameManager.is_paused or InterfaceStack.is_any_open():
		return false
	for panel in _watched:
		if is_instance_valid(panel) and panel.visible:
			return false
	return true


func apply() -> void:
	_last_wanted = wants_capture()
	requested_mode = Input.MOUSE_MODE_CAPTURED if _last_wanted else Input.MOUSE_MODE_VISIBLE
	MouseCapture.set_mode(requested_mode)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	apply.call_deferred()


func _process(_delta: float) -> void:
	if wants_capture() != _last_wanted:
		apply()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		apply()
