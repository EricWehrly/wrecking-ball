extends GutTest
## The swing's mode machine and constraints, ticked without a scene: spin up around the hand,
## carry the spin, launch forward to long reach, reel back to flail.

const DELTA := 1.0 / 60.0
const CENTER := Vector3.ZERO
const FORWARD := Vector3.FORWARD

var _sim: SwingSim
var _hand := Vector3(0.0, 8.0, 0.0)


func before_each() -> void:
	_sim = SwingSim.new()
	_sim.reset(_hand, _hand + Vector3(0.4, -1.2, 0.0))


func _tick(seconds: float) -> void:
	for step in int(round(seconds / DELTA)):
		_sim.step(DELTA, _hand, CENTER, FORWARD)


func _planar_distance(point: Vector3) -> float:
	var offset := point - _hand
	return Vector2(offset.x, offset.z).length()


func test_an_idle_ball_hangs_below_the_hand_on_the_chain() -> void:
	_tick(4.0)
	assert_almost_eq(_sim.ball_position.distance_to(_hand), _sim.flail_length, 0.05, "chain taut at flail length")
	assert_lt(_sim.ball_position.y, _hand.y - _sim.flail_length * 0.9, "hangs toward the raft centre")


func test_a_press_spins_the_ball_up_onto_the_orbit() -> void:
	_sim.press()
	_tick(2.0)
	assert_eq(_sim.mode, SwingSim.Mode.SPIN)
	assert_almost_eq(absf(_sim.spin_rate), _sim.spin_rate_max, 0.01, "spooled to full rate")
	assert_almost_eq(_planar_distance(_sim.ball_position), _sim.spin_radius, 0.05, "on the orbit radius")
	assert_almost_eq(_sim.ball_position.y, _hand.y, 0.05, "in the hand's tangent plane")


func test_the_spin_follows_the_hand() -> void:
	_sim.press()
	_tick(2.0)
	_hand += Vector3(0.0, 0.0, 0.8)
	_tick(1.0)
	assert_almost_eq(_planar_distance(_sim.ball_position), _sim.spin_radius, 0.1, "orbit re-centred on the moved hand")


func test_a_second_press_launches_forward_and_reaches_long() -> void:
	_sim.press()
	_tick(2.0)
	_sim.press()
	var launched := false
	for step in 120:
		_sim.step(DELTA, _hand, CENTER, FORWARD)
		if _sim.mode == SwingSim.Mode.FLIGHT:
			launched = true
			break
	assert_true(launched, "released within one revolution")
	var direction := Vector3(_sim.ball_velocity.x, 0.0, _sim.ball_velocity.z).normalized()
	assert_gt(direction.dot(FORWARD), cos(deg_to_rad(30.0)), "leaves going forward (plus the chain paying out)")
	var start_direction := Vector3(_sim.ball_position.x - _hand.x, 0.0, _sim.ball_position.z - _hand.z).normalized()
	var farthest := 0.0
	var swept := 0.0
	for step in 75:
		_sim.step(DELTA, _hand, CENTER, FORWARD)
		farthest = maxf(farthest, _sim.ball_position.distance_to(_hand))
		var now := Vector3(_sim.ball_position.x - _hand.x, 0.0, _sim.ball_position.z - _hand.z).normalized()
		swept = maxf(swept, rad_to_deg(start_direction.angle_to(now)))
	assert_gt(farthest, _sim.reach_length * 0.95, "the chain pays out to its reach")
	assert_gt(swept, 120.0, "a wide sweep, not a dead stop at full length")


func test_after_a_launch_the_chain_reels_back_to_flail() -> void:
	_sim.press()
	_tick(2.0)
	_sim.press()
	_tick(7.0)
	assert_eq(_sim.mode, SwingSim.Mode.FLAIL)
	assert_almost_eq(_sim.chain_length, _sim.flail_length, 0.001)
	assert_eq(_sim.launches, 1)
