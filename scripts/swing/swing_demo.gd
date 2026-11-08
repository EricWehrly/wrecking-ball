class_name SwingDemo
extends Node
## Scripted hand and clicks for the review clip: flail the ball around, click to spin it up in
## front, carry the spin behind the head, click to launch a long-reach swing, reel back, flail.
## Drives a `WreckingRig` exactly as the mouse would (hand offset + presses), then quits.

const SPIN_PRESS_SECONDS := 2.4
const LAUNCH_PRESS_SECONDS := 5.6
const END_SECONDS := 10.5
const BEHIND_HEAD := Vector2(0.05, -0.8)

var _rig: WreckingRig
var _time := 0.0
var _spin_pressed := false
var _launch_pressed := false
var _launch_time := -1.0


func drive(rig: WreckingRig) -> void:
	_rig = rig


func _physics_process(delta: float) -> void:
	if _rig == null:
		return
	_time += delta
	if not _spin_pressed and _time >= SPIN_PRESS_SECONDS:
		_spin_pressed = true
		_rig.press_swing()
	if not _launch_pressed and _time >= LAUNCH_PRESS_SECONDS:
		_launch_pressed = true
		_rig.press_swing()
	if _launch_time < 0.0 and _rig.sim.mode == SwingSim.Mode.FLIGHT:
		_launch_time = _time
	_rig.set_hand_offset(_hand_offset())
	if _time >= END_SECONDS:
		get_tree().quit()


func _hand_offset() -> Vector2:
	if _time < SPIN_PRESS_SECONDS:
		return Vector2(sin(_time * 4.2) * 0.7, 0.25 + sin(_time * 2.6) * 0.35)
	if _launch_time < 0.0:
		var carry := smoothstep(SPIN_PRESS_SECONDS + 1.0, SPIN_PRESS_SECONDS + 2.4, _time)
		return Vector2(0.0, 0.2).lerp(BEHIND_HEAD, carry)
	var since_launch := _time - _launch_time
	if since_launch < 3.2:
		return BEHIND_HEAD.lerp(Vector2(-0.2, 0.6), smoothstep(0.0, 0.35, since_launch))
	var flail_time := since_launch - 3.2
	return Vector2(sin(flail_time * 3.5) * 0.5, 0.3)
