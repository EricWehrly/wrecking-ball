class_name SwingControls
extends RefCounted
## Turns the two swing buttons into what the sim does (docs/SWING_CONTROLS.md). Holding accelerate
## spins the ball up; a tap of the lock button freezes the rate; holding lock past a tap brakes
## (and releasing leaves the rate where it is); with neither the spin decays. Accelerate pressed
## while locked launches. `release_launches` is the experiment: letting go of accelerate while
## spinning also launches. Accelerate pressed while an attack is imminent is a parry instead, and
## that press does nothing else until released.

const CHAIN_STEP_METERS := 0.5

var release_launches := true
var is_locked := false

var _lock_press := PressDuration.new()
var _accelerate_was_down := false
var _was_accelerating := false
var _ignore_accelerate_until_release := false
var _launch_pending := false


## True when this tick's accelerate press is a parry.
func step(sim: SwingSim, delta: float, accelerate_down: bool, lock_down: bool, attack_imminent := false) -> bool:
	_lock_press.step(lock_down, delta)
	var pressed := accelerate_down and not _accelerate_was_down
	_accelerate_was_down = accelerate_down
	if not accelerate_down:
		_ignore_accelerate_until_release = false
	if not sim.is_spinning():
		is_locked = false
		_launch_pending = false
	var parrying := pressed and attack_imminent
	if parrying:
		_ignore_accelerate_until_release = true
	elif pressed and is_locked and sim.mode == SwingSim.Mode.SPIN:
		_request_launch(sim)
		_ignore_accelerate_until_release = true
	var accelerating := accelerate_down and not _ignore_accelerate_until_release
	if accelerating:
		is_locked = false
		if not sim.is_spinning():
			sim.request_spin()
	elif _was_accelerating and release_launches and sim.mode == SwingSim.Mode.SPIN and not is_locked:
		_request_launch(sim)
	_was_accelerating = accelerating
	if sim.is_spinning() and (_lock_press.tapped or _lock_press.brake_ended):
		is_locked = true
	sim.drive = _drive_for(sim, accelerating)
	return parrying


func _request_launch(sim: SwingSim) -> void:
	sim.request_launch()
	is_locked = false
	_launch_pending = true


func _drive_for(sim: SwingSim, accelerating: bool) -> SwingSim.Drive:
	if sim.mode == SwingSim.Mode.ARMED or _launch_pending:
		return SwingSim.Drive.HOLD
	if accelerating:
		return SwingSim.Drive.ACCELERATE
	if _lock_press.braking:
		return SwingSim.Drive.BRAKE
	if is_locked:
		return SwingSim.Drive.HOLD
	return SwingSim.Drive.DECAY
