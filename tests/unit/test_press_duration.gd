extends GutTest
## One button as a tap (0.12 s to 1.5 s, lock) or a long hold (brake), ticked without a clock.

const DELTA := 0.01

var _press := PressDuration.new()


func _hold(seconds: float) -> void:
	for step in int(round(seconds / DELTA)):
		_press.step(true, DELTA)


func _release() -> void:
	_press.step(false, DELTA)


func test_a_press_shorter_than_the_minimum_is_a_bump_not_a_tap() -> void:
	_hold(0.08)
	_release()
	assert_false(_press.tapped)
	assert_false(_press.brake_ended)


func test_a_press_between_the_limits_is_a_tap_on_release() -> void:
	_hold(0.5)
	assert_false(_press.tapped, "nothing until it is released")
	_release()
	assert_true(_press.tapped)
	_press.step(false, DELTA)
	assert_false(_press.tapped, "a tap is reported once")


func test_the_tap_limits_are_just_over_the_minimum_and_just_under_the_maximum() -> void:
	_hold(PressDuration.TAP_MIN_SECONDS + 0.02)
	_release()
	assert_true(_press.tapped, "just over the minimum")
	_hold(PressDuration.TAP_MAX_SECONDS - 0.05)
	_release()
	assert_true(_press.tapped, "just under the maximum")


func test_holding_to_the_maximum_brakes_until_release() -> void:
	_hold(PressDuration.TAP_MAX_SECONDS - 0.05)
	assert_false(_press.braking)
	_hold(0.1)
	assert_true(_press.braking)
	_release()
	assert_false(_press.braking)
	assert_false(_press.tapped, "a long hold is not a tap")
	assert_true(_press.brake_ended)


func test_a_new_press_starts_counting_from_zero() -> void:
	_hold(2.0)
	_release()
	_hold(0.5)
	assert_false(_press.braking)
	_release()
	assert_true(_press.tapped)
