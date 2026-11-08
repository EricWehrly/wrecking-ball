extends Control
## HUD displaying current speed and control info.

@onready var speed_label: HudReadout = %SpeedReadout
@onready var control_mode_label: HudReadout = %ControlModeReadout
@onready var fps_label: HudReadout = %FPSReadout
@onready var bounce_counter_label: HudReadout = %BounceReadout

var _ball: Ball
var _bounce_count: int = 0


func _ready() -> void:
	EventBus.subscribe(ControlSchemeChanged, _on_scheme_changed)
	_update_scheme_display()


func _process(_delta: float) -> void:
	if fps_label:
		fps_label.text = "FPS: %d" % Engine.get_frames_per_second()
	
	if _ball and speed_label:
		speed_label.text = "Speed: %.1f m/s" % _ball.current_speed


func _exit_tree() -> void:
	EventBus.unsubscribe(BallBounced, _on_ball_bounced)
	EventBus.unsubscribe(ControlSchemeChanged, _on_scheme_changed)


func set_ball(ball: Ball) -> void:
	EventBus.unsubscribe(BallBounced, _on_ball_bounced)
	_ball = ball
	if _ball:
		EventBus.subscribe(BallBounced, _on_ball_bounced)


func _on_ball_bounced(event: BallBounced) -> void:
	if event.ball != _ball:
		return
	_bounce_count += 1
	if bounce_counter_label:
		bounce_counter_label.text = "Bounces: %d" % _bounce_count


func _on_scheme_changed(_event: ControlSchemeChanged) -> void:
	_update_scheme_display()


func _update_scheme_display() -> void:
	if control_mode_label and InputManager.current_scheme:
		var mode_names := ["Force", "Velocity", "Hybrid", "Tank"]
		var mode_index := InputManager.current_scheme.control_mode
		control_mode_label.text = "Control Mode: " + mode_names[mode_index]
