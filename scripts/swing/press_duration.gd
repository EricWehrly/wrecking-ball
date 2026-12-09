class_name PressDuration
extends RefCounted
## One button read as a tap or a long hold, ticked with the frame's delta (no clock, so tests drive
## it). Released after `TAP_MIN_SECONDS` but before `TAP_MAX_SECONDS` is a tap; shorter is ignored
## as a bump; held to `TAP_MAX_SECONDS` it is braking until released.

const TAP_MIN_SECONDS := 0.12
const TAP_MAX_SECONDS := 1.5

## True for the one step on which the button was released as a tap.
var tapped := false
## True for the one step on which a brake hold was released.
var brake_ended := false
## True while the button is held past `TAP_MAX_SECONDS`.
var braking := false
var held_seconds := 0.0

var _was_held := false


func step(held: bool, delta: float) -> void:
	tapped = false
	brake_ended = false
	if held:
		held_seconds += delta
	elif _was_held:
		tapped = held_seconds >= TAP_MIN_SECONDS and held_seconds < TAP_MAX_SECONDS
		brake_ended = held_seconds >= TAP_MAX_SECONDS
		held_seconds = 0.0
	braking = held and held_seconds >= TAP_MAX_SECONDS
	_was_held = held
