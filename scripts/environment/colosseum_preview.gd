extends Node3D
## Dev preview of the drowned colosseum from the player's viewpoint. Keys: 1 player view, 2 wide,
## 3 gate close-up, G toggle the curtain gate. Prints fps and draw calls every two seconds.

## Camera position, look target pairs.
const SHOTS: PackedVector3Array = [
	Vector3(0.0, 12.0, 9.0), Vector3(0.0, 7.0, -20.0),
	Vector3(20.0, 46.0, 72.0), Vector3(0.0, 4.0, -14.0),
	Vector3(-6.0, 6.0, -12.0), Vector3(0.0, 9.0, -38.0),
]

@onready var _camera: Camera3D = $Camera3D
@onready var _colosseum: DrownedColosseum = $DrownedColosseum

var _stats_timer: float = 0.0


func _ready() -> void:
	var shot: int = int(OS.get_environment("COLOSSEUM_SHOT")) if OS.has_environment("COLOSSEUM_SHOT") else 0
	_use_shot(clampi(shot, 0, SHOTS.size() / 2 - 1))
	if OS.get_environment("COLOSSEUM_GATE_OPEN") == "1":
		_colosseum.gate().open(0.0)


func _use_shot(index: int) -> void:
	_camera.look_at_from_position(SHOTS[index * 2], SHOTS[index * 2 + 1], Vector3.UP)


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			_use_shot(0)
		KEY_2:
			_use_shot(1)
		KEY_3:
			_use_shot(2)
		KEY_G:
			var gate: CurtainGate = _colosseum.gate()
			if gate.is_closed():
				gate.open(2.5)
			else:
				gate.close(2.5)


func _process(delta: float) -> void:
	_stats_timer += delta
	if _stats_timer < 2.0:
		return
	_stats_timer = 0.0
	print("colosseum_preview fps=%d draw_calls=%d objects=%d primitives=%d" % [
		Engine.get_frames_per_second(),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
