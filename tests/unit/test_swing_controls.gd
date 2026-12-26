extends GutTest
## The swing buttons as the sim sees them: hold to accelerate, tap to lock, hold lock to brake,
## accelerate while locked to launch, nothing held to decay and come to rest.

const DELTA := 1.0 / 60.0
const CENTER := Vector3.ZERO
const FORWARD := Vector3.FORWARD

var _sim: SwingSim
var _controls: SwingControls
var _hand := Vector3(0.0, 8.0, 0.0)


func before_each() -> void:
	_sim = SwingSim.new()
	_sim.reset(_hand, _hand + Vector3(0.4, -1.2, 0.0))
	_controls = SwingControls.new()
	_controls.release_launches = false


func _tick(seconds: float, accelerate: bool, lock: bool) -> void:
	for step in int(round(seconds / DELTA)):
		_controls.step(_sim, DELTA, accelerate, lock)
		_sim.step(DELTA, _hand, CENTER, FORWARD)


func _tap_lock() -> void:
	_tick(0.3, false, true)
	_tick(DELTA * 2.0, false, false)


func _spin_up(seconds: float) -> void:
	_tick(seconds, true, false)


func test_holding_accelerate_spins_the_ball_up_gradually() -> void:
	_spin_up(0.3)
	assert_eq(_sim.mode, SwingSim.Mode.SPIN)
	var early := absf(_sim.spin_rate)
	assert_gt(early, 0.5)
	assert_lt(early, _sim.spin_rate_max * 0.9, "not at full rate yet")
	_spin_up(1.5)
	assert_almost_eq(absf(_sim.spin_rate), _sim.spin_rate_max, 0.05)


func test_a_tap_of_lock_freezes_the_rate() -> void:
	_spin_up(0.5)
	_tick(DELTA * 2.0, false, false)
	_tap_lock()
	var locked_rate := _sim.spin_rate
	_tick(2.0, false, false)
	assert_true(_controls.is_locked)
	assert_almost_eq(_sim.spin_rate, locked_rate, 0.001)


func test_nothing_held_decays_the_spin_and_reels_the_chain_in() -> void:
	_spin_up(2.0)
	var radius_at_speed := _sim.ball_position.distance_to(_hand)
	_tick(1.5, false, false)
	assert_lt(absf(_sim.spin_rate), _sim.spin_rate_max)
	assert_lt(_sim.ball_position.distance_to(_hand), radius_at_speed, "the chain reels in as it slows")


func test_a_decaying_ball_comes_to_rest_below_the_rest_rate() -> void:
	_spin_up(2.0)
	_tick(8.0, false, false)
	assert_false(_sim.is_spinning())
	assert_true(_sim.mode == SwingSim.Mode.REEL or _sim.mode == SwingSim.Mode.FLAIL)
	_tick(2.0, false, false)
	assert_eq(_sim.mode, SwingSim.Mode.FLAIL)


func test_holding_lock_past_a_tap_brakes_and_release_keeps_the_rate() -> void:
	_spin_up(2.0)
	_tick(DELTA * 2.0, false, false)
	_tick(PressDuration.TAP_MAX_SECONDS + 0.1, false, true)
	var braked_to := absf(_sim.spin_rate)
	assert_lt(braked_to, _sim.spin_rate_max * 0.9, "braking lowered the rate")
	_tick(0.5, false, true)
	assert_lt(absf(_sim.spin_rate), braked_to, "still braking while held")
	_tick(DELTA * 2.0, false, false)
	var kept := _sim.spin_rate
	_tick(1.0, false, false)
	assert_almost_eq(_sim.spin_rate, kept, 0.001, "released: the rate stays")


func test_accelerate_while_locked_launches() -> void:
	_spin_up(2.0)
	_tick(DELTA * 2.0, false, false)
	_tap_lock()
	var launched := false
	for step in 240:
		_controls.step(_sim, DELTA, true, false)
		_sim.step(DELTA, _hand, CENTER, FORWARD)
		if _sim.mode == SwingSim.Mode.FLIGHT:
			launched = true
			break
	assert_true(launched, "the press while locked arms the launch and it goes within a turn")
	assert_false(_controls.is_locked)


func test_holding_accelerate_after_a_launch_does_not_start_another_spin() -> void:
	_spin_up(2.0)
	_tick(DELTA * 2.0, false, false)
	_tap_lock()
	_tick(4.0, true, false)
	assert_ne(_sim.mode, SwingSim.Mode.SPIN, "the held button is spent by the launch")


func test_releasing_accelerate_launches_when_the_option_is_on() -> void:
	_controls.release_launches = true
	_spin_up(2.0)
	var launched := false
	for step in 240:
		_controls.step(_sim, DELTA, false, false)
		_sim.step(DELTA, _hand, CENTER, FORWARD)
		if _sim.mode == SwingSim.Mode.FLIGHT:
			launched = true
			break
	assert_true(launched)


func test_releasing_accelerate_decays_when_the_option_is_off() -> void:
	_spin_up(2.0)
	_tick(0.5, false, false)
	assert_eq(_sim.mode, SwingSim.Mode.SPIN)
	assert_lt(absf(_sim.spin_rate), _sim.spin_rate_max)


func test_chain_length_is_clamped_between_rest_and_reach() -> void:
	_sim.adjust_spin_radius(100.0)
	assert_eq(_sim.spin_radius, _sim.reach_length)
	_sim.adjust_spin_radius(-100.0)
	assert_eq(_sim.spin_radius, _sim.flail_length)


func test_a_longer_chain_orbits_wider() -> void:
	_sim.adjust_spin_radius(3.0)
	_spin_up(3.0)
	var offset := _sim.ball_position - _hand
	assert_almost_eq(Vector2(offset.x, offset.z).length(), _sim.spin_radius, 0.1)


func _press_into_an_attack() -> bool:
	return _controls.step(_sim, DELTA, true, false, true)


func test_a_press_while_an_attack_is_imminent_parries_instead_of_spinning() -> void:
	assert_true(_press_into_an_attack())
	assert_false(_sim.is_spinning())


func test_a_parry_press_stays_spent_until_released() -> void:
	_press_into_an_attack()
	_tick(0.5, true, false)
	assert_false(_sim.is_spinning(), "still the same press")
	_tick(DELTA * 2.0, false, false)
	_spin_up(0.3)
	assert_true(_sim.is_spinning(), "a fresh press spins up")


func test_a_parry_press_while_locked_does_not_launch() -> void:
	_spin_up(2.0)
	_tick(DELTA * 2.0, false, false)
	_tap_lock()
	assert_true(_press_into_an_attack())
	_tick(2.0, true, false)
	assert_eq(_sim.mode, SwingSim.Mode.SPIN)
	assert_true(_controls.is_locked)


func test_a_button_already_held_when_the_attack_comes_is_not_a_parry() -> void:
	_spin_up(0.3)
	assert_false(_press_into_an_attack())
	assert_true(_sim.is_spinning())
