class_name SwingSim
extends RefCounted
## The wrecking ball on its chain, held in one hand. Kinematic: a position, a velocity and a
## chain-length constraint to the hand; no engine physics. The only pull is the raft's radial
## settle (toward the raft centre), which makes an idle ball hang below the hand like a pendulum.
##
## Modes, advanced by `press()` (left click):
## - FLAIL: the ball trails the hand on a short chain and goes wherever the hand drags it.
## - SPIN (press from FLAIL or REEL): the ball is pulled onto an orbit around the hand in the
##   hand's tangent plane, and spools up. Moving the hand carries the orbit with it.
## - ARMED (press while spinning): still spinning; launches at the first point in the orbit where
##   the ball's velocity faces `forward`, so a launch always starts forward.
## - FLIGHT: the big swing. The chain pays out toward `reach_length` while the ball keeps its
##   boosted speed along the orbit, so it sweeps a wide arc around the hand (for a counter-clockwise
##   spin: from the right, across the front, to the left). A taut chain alone would kill a straight
##   release at full length, so the sweep is kinematic, like the spin.
##   `tilt_sweep` tips the sweep's plane about the launch direction, so the arc can dip down the
##   raft's curve or rise over something.
## - REEL: the chain shortens back to `flail_length`, then FLAIL.
##
## Spin direction: the way the hand has been circling when the spin starts (seen from above); with
## no clear circling, the way the ball is already going round the hand; with neither, counter-clockwise.

enum Mode { FLAIL, SPIN, ARMED, FLIGHT, REEL }

## What the player is doing to the spin. AUTO is the scripted behaviour (`press()`: spool to full
## rate); the rest are set each tick by `SwingControls`: ACCELERATE spools up, HOLD keeps the
## rate, BRAKE and DECAY slow it, and the chain reels in as it slows until the ball rests.
enum Drive { AUTO, ACCELERATE, HOLD, BRAKE, DECAY }

## A caught ball hangs this far from the catch (m).
const BOUND_HANG := 0.45

var flail_length := 1.6
var spin_radius := 2.0
var reach_length := 11.0
## Radians per second at full spin.
var spin_rate_max := 9.5
var spin_spool_seconds := 0.9
## How fast the ball is drawn onto the spin orbit (per second).
var spin_capture_rate := 8.0
var release_tolerance_degrees := 14.0
var launch_boost := 1.3
## How fast the chain pays out toward `reach_length` during the sweep (per second).
var payout_rate := 6.0
## Pull toward the raft centre in FLAIL and REEL (m/s^2).
var settle_acceleration := 12.0
var flail_damping := 0.8
var flight_damping := 0.15
var reel_damping := 2.0
var sweep_seconds := 1.3
var reel_speed := 9.0
var max_ball_speed := 45.0
var max_sweep_tilt_degrees := 65.0
## How far a launch's aim can wander either way (a wounded chain arm), degrees.
var aim_wander_degrees := 0.0
## Radians of hand circling that decide a spin's direction; older circling fades over `hand_turn_memory` seconds.
var hand_turn_threshold := 0.6
var hand_turn_memory := 0.35
## Share of full spin rate a tangled chain (a netter's catch) can reach.
var tangled_spin_share := 0.3
## Radians per second squared the spin loses under BRAKE and under DECAY (nothing held, not locked).
var brake_rate := 16.0
var decay_rate := 2.5
## Below this spin rate (rad/s) a braking or decaying ball is no use even as a block: it comes to rest.
var rest_rate := 1.5

var drive := Drive.AUTO
var mode := Mode.FLAIL
var ball_position := Vector3.ZERO
var ball_velocity := Vector3.ZERO
var chain_length := 1.6
## Signed, radians per second about the hand's up (positive = counter-clockwise seen from above).
var spin_rate := 0.0
var chain_taut := false
var flight_time := 0.0
var launches := 0

var _press_queued := false
var _spin_queued := false
var _launch_queued := false
var _last_hand := Vector3.ZERO
var _has_last_hand := false
var _sweep_speed := 0.0
var _sweep_axis := Vector3.FORWARD
var _sweep_tilt := 0.0
var _last_hand_velocity := Vector3.ZERO
## Signed radians the hand's velocity has turned through recently (positive = counter-clockwise).
var _hand_turn := 0.0
var _tangle_left := 0.0
var _rng := RandomNumberGenerator.new()
var _bound := false
var _bound_anchor := Vector3.ZERO


func reset(hand: Vector3, rest_position: Vector3) -> void:
	mode = Mode.FLAIL
	ball_position = rest_position
	ball_velocity = Vector3.ZERO
	chain_length = flail_length
	spin_rate = 0.0
	drive = Drive.AUTO
	_press_queued = false
	_spin_queued = false
	_launch_queued = false
	_last_hand = hand
	_has_last_hand = true


func press() -> void:
	_press_queued = true


## Starts the spin from FLAIL or REEL (ignored otherwise).
func request_spin() -> void:
	_spin_queued = true


## Arms a launch from SPIN (ignored otherwise): the ball goes when the sweep faces forward.
func request_launch() -> void:
	_launch_queued = true


## The player's chain length: how far out the ball spins, from the resting chain to full reach.
func adjust_spin_radius(meters: float) -> void:
	spin_radius = clampf(spin_radius + meters, flail_length, reach_length)


func is_spinning() -> bool:
	return mode == Mode.SPIN or mode == Mode.ARMED


func ball_speed() -> float:
	return ball_velocity.length()


## One tick. `forward` is where a launch should go (flattened onto the hand's tangent plane).
func step(delta: float, hand: Vector3, raft_center: Vector3, forward: Vector3) -> void:
	if delta <= 0.0:
		return
	var hand_velocity := (hand - _last_hand) / delta if _has_last_hand else Vector3.ZERO
	_last_hand = hand
	_has_last_hand = true
	_tangle_left = maxf(_tangle_left - delta, 0.0)
	var up := (hand - raft_center).normalized()
	_track_hand_turn(delta, hand_velocity, up)
	if _bound:
		_press_queued = false
		_spin_queued = false
		_launch_queued = false
		_step_bound(delta)
		ball_velocity = ball_velocity.limit_length(max_ball_speed)
		return
	_consume_press(hand, up)
	match mode:
		Mode.FLAIL:
			_step_tethered(delta, hand, hand_velocity, raft_center, flail_damping)
		Mode.SPIN, Mode.ARMED:
			_step_spin(delta, hand, up, forward)
		Mode.FLIGHT:
			_step_sweep(delta, hand, up)
		Mode.REEL:
			chain_length = move_toward(chain_length, flail_length, reel_speed * delta)
			_step_tethered(delta, hand, hand_velocity, raft_center, reel_damping)
			if is_equal_approx(chain_length, flail_length):
				mode = Mode.FLAIL
	ball_velocity = ball_velocity.limit_length(max_ball_speed)


## Radians to tip the sweep plane by (only during FLIGHT); clamped to `max_sweep_tilt_degrees`.
## A net fouls the chain for `seconds`: the spin can't spool past `tangled_spin_share`.
func tangle(seconds: float) -> void:
	_tangle_left = maxf(_tangle_left, seconds)


func is_tangled() -> bool:
	return _tangle_left > 0.0


## Something has caught the chain at `anchor` (a scissor's blade): the ball stalls and hangs from
## there, and presses do nothing, until `release`. Call each tick with where the catch is now.
func bind(anchor: Vector3) -> void:
	if not _bound:
		mode = Mode.FLAIL
		spin_rate = 0.0
		chain_length = flail_length
	_bound = true
	_bound_anchor = anchor


func release() -> void:
	_bound = false


func is_bound() -> bool:
	return _bound


## How far the hand is past slack from the catch: the chain is pulling on whatever holds it.
func bound_strain(hand: Vector3) -> float:
	return maxf(hand.distance_to(_bound_anchor) - flail_length, 0.0) if _bound else 0.0


func _step_bound(delta: float) -> void:
	var offset := ball_position - _bound_anchor
	var hang := offset.normalized() * BOUND_HANG if offset.length_squared() > 1e-6 else Vector3.DOWN * BOUND_HANG
	var next_position := ball_position.lerp(_bound_anchor + hang, 1.0 - exp(-10.0 * delta))
	ball_velocity = (next_position - ball_position) / delta
	ball_position = next_position
	chain_taut = true


func tilt_sweep(radians: float) -> void:
	if mode != Mode.FLIGHT:
		return
	var limit := deg_to_rad(max_sweep_tilt_degrees)
	_sweep_tilt = clampf(_sweep_tilt + radians, -limit, limit)


func sweep_tilt() -> float:
	return _sweep_tilt


func hand_turn() -> float:
	return _hand_turn


func _track_hand_turn(delta: float, hand_velocity: Vector3, up: Vector3) -> void:
	_hand_turn *= exp(-delta / hand_turn_memory)
	var now := hand_velocity - up * hand_velocity.dot(up)
	var before := _last_hand_velocity - up * _last_hand_velocity.dot(up)
	_last_hand_velocity = hand_velocity
	if now.length() < 0.3 or before.length() < 0.3:
		return
	_hand_turn += before.signed_angle_to(now, up)


func _consume_press(hand: Vector3, up: Vector3) -> void:
	if _spin_queued:
		_spin_queued = false
		if mode == Mode.FLAIL or mode == Mode.REEL:
			_start_spin(hand, up)
	if _launch_queued:
		_launch_queued = false
		if mode == Mode.SPIN:
			mode = Mode.ARMED
	if not _press_queued:
		return
	_press_queued = false
	match mode:
		Mode.FLAIL, Mode.REEL:
			_start_spin(hand, up)
		Mode.SPIN:
			mode = Mode.ARMED


func _start_spin(hand: Vector3, up: Vector3) -> void:
	var offset := ball_position - hand
	var angular_momentum := up.dot(offset.cross(ball_velocity))
	var direction := 1.0 if angular_momentum >= -0.5 else -1.0
	if absf(_hand_turn) >= hand_turn_threshold:
		direction = signf(_hand_turn)
	var planar_distance := maxf(RaftFrame.tangent(offset, up).dot(offset), 0.25)
	var carried_rate := absf(angular_momentum) / (planar_distance * planar_distance)
	spin_rate = direction * minf(carried_rate, spin_rate_max)
	mode = Mode.SPIN
	chain_length = maxf(flail_length, spin_radius)


func _step_spin(delta: float, hand: Vector3, up: Vector3, forward: Vector3) -> void:
	var offset := ball_position - hand
	var vertical := offset.dot(up)
	var planar := offset - up * vertical
	var direction := planar.normalized() if planar.length_squared() > 1e-6 else RaftFrame.tangent(forward, up).cross(up)
	var spin_sign := signf(spin_rate) if spin_rate != 0.0 else 1.0
	var top_rate := spin_rate_max * (tangled_spin_share if is_tangled() else 1.0)
	_apply_drive(delta, spin_sign, top_rate)
	if _has_come_to_rest():
		spin_rate = 0.0
		mode = Mode.REEL
		return
	direction = direction.rotated(up, spin_rate * delta)
	var capture := 1.0 - exp(-spin_capture_rate * delta)
	var radius := lerpf(planar.length(), _orbit_radius(), capture)
	var height := lerpf(vertical, 0.0, capture)
	var next_position := hand + direction * radius + up * height
	ball_velocity = (next_position - ball_position) / delta
	ball_position = next_position
	chain_length = radius
	chain_taut = true
	if mode == Mode.ARMED and _faces_forward(direction, up, forward, spin_sign):
		_launch(up.cross(direction) * spin_sign)


## An armed ball holds its rate so the launch speed is the one the player set.
func _apply_drive(delta: float, spin_sign: float, top_rate: float) -> void:
	var active := Drive.HOLD if mode == Mode.ARMED and drive != Drive.AUTO else drive
	match active:
		Drive.AUTO, Drive.ACCELERATE:
			spin_rate = move_toward(spin_rate, spin_sign * top_rate, spin_rate_max / spin_spool_seconds * delta)
		Drive.BRAKE:
			spin_rate = move_toward(spin_rate, 0.0, brake_rate * delta)
		Drive.DECAY:
			spin_rate = move_toward(spin_rate, 0.0, decay_rate * delta)


func _is_slowing() -> bool:
	return mode == Mode.SPIN and (drive == Drive.BRAKE or drive == Drive.DECAY)


func _has_come_to_rest() -> bool:
	return _is_slowing() and absf(spin_rate) < rest_rate


## The chain reels in as the spin slows, so a slow ball hangs close to the hand.
func _orbit_radius() -> float:
	if not _is_slowing():
		return spin_radius
	return lerpf(flail_length, spin_radius, clampf(absf(spin_rate) / spin_rate_max, 0.0, 1.0))


func _faces_forward(direction: Vector3, up: Vector3, forward: Vector3, spin_sign: float) -> bool:
	var flat_forward := RaftFrame.tangent(forward, up)
	if flat_forward == Vector3.ZERO:
		return true
	var travel := up.cross(direction) * spin_sign
	return travel.dot(flat_forward) >= cos(deg_to_rad(release_tolerance_degrees))


func _launch(travel: Vector3) -> void:
	_sweep_axis = travel.normalized()
	if aim_wander_degrees > 0.0:
		var wander := deg_to_rad(_rng.randf_range(-aim_wander_degrees, aim_wander_degrees))
		_sweep_axis = _sweep_axis.rotated(Vector3.UP, wander)
	_sweep_tilt = 0.0
	_sweep_speed = absf(spin_rate) * spin_radius * launch_boost
	mode = Mode.FLIGHT
	flight_time = 0.0
	launches += 1


func _step_sweep(delta: float, hand: Vector3, raft_up: Vector3) -> void:
	flight_time += delta
	var up := raft_up.rotated(_sweep_axis, _sweep_tilt)
	var offset := ball_position - hand
	var vertical := offset.dot(up)
	var planar := offset - up * vertical
	var radius := lerpf(planar.length(), reach_length, 1.0 - exp(-payout_rate * delta))
	_sweep_speed *= exp(-flight_damping * delta)
	var direction := planar.normalized() if planar.length_squared() > 1e-6 else up.cross(Vector3.FORWARD).normalized()
	var spin_sign := signf(spin_rate) if spin_rate != 0.0 else 1.0
	direction = direction.rotated(up, spin_sign * _sweep_speed / maxf(radius, 0.5) * delta)
	var next_position := hand + direction * radius + up * lerpf(vertical, 0.0, 1.0 - exp(-4.0 * delta))
	ball_velocity = (next_position - ball_position) / delta
	ball_position = next_position
	chain_length = radius
	chain_taut = true
	if flight_time >= sweep_seconds:
		spin_rate = 0.0
		mode = Mode.REEL


func _step_tethered(delta: float, hand: Vector3, hand_velocity: Vector3, raft_center: Vector3, damping: float) -> void:
	var toward_center := (raft_center - ball_position).normalized()
	ball_velocity += toward_center * settle_acceleration * delta
	ball_velocity *= exp(-damping * delta)
	ball_position += ball_velocity * delta
	chain_taut = _apply_chain(hand, hand_velocity)


## Keeps the ball within `chain_length` of the hand. A taut chain removes only the ball's speed
## away from the hand (relative to the hand's own motion), so a yank drags the ball along and a
## sweep keeps its tangential speed. Returns whether the chain is taut.
func _apply_chain(hand: Vector3, hand_velocity: Vector3) -> bool:
	var offset := ball_position - hand
	var distance := offset.length()
	if distance <= chain_length or distance < 1e-6:
		return false
	var normal := offset / distance
	ball_position = hand + normal * chain_length
	var outward := (ball_velocity - hand_velocity).dot(normal)
	if outward > 0.0:
		ball_velocity -= normal * outward
	return true
