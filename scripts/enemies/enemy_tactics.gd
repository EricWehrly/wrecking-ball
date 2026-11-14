class_name EnemyTactics
extends RefCounted
## How a fighter picks its moment, on top of `RaftEnemy`'s footwork and swings. Squared up at its
## ring distance it plants (braced, facing its man) and circles in short pulses, rolling its ball
## sideways round his rather than straight at it. It strikes into an opening (`opening`) at once;
## without one it waits out its `patience`, then feints or presses. After an exchange it backs off
## and squares up again (`is_resetting`).
##
## Personality comes from the archetype: a thug is eager (short patience, quick to feint), a brute
## slow to circle and long to reset, a spearman patient at range.

enum Opening { NONE, RECOVERING, OUTSPEEDS_WINDUP, OFF_BALANCE, DRIVEN_DOWN, LOOKING_AWAY, ROLLING, BALL_OUT }

## Off balance: sliding at this share of walking speed or more (`RaftWalker.stagger`).
const OFF_BALANCE_STAGGER := 0.35
## Driven down his ball: standing lower than this (the vertical part of the radial up), so a
## fighter presses a man it has just knocked down his ball rather than letting him climb back.
const DRIVEN_DOWN_UP := 0.6
## Looking away: his facing against the way to the attacker (dot product) below this.
const LOOKING_AWAY_FACING := 0.3
## Rolling his ball: jogging with its top moving at least this fast (m/s).
const ROLLING_TOP_SPEED := 0.9
## Seconds of each circling pulse and each planted pause between them (ranges).
const CIRCLE_PULSE := Vector2(0.7, 1.3)
const PLANT_PAUSE := Vector2(0.5, 1.1)
## Seconds before it switches which way it circles (range).
const CIRCLE_FLIP := Vector2(2.5, 5.0)
## While resetting it wants this much more gap than its `engage_gap` (m).
const RESET_EXTRA_GAP := 0.4
## A feint is this share of a full wind-up, then it drops its guard pose for this long before
## the real one may come.
const FEINT_SHARE := 0.45
const AFTER_FEINT_PATIENCE := 0.35
## Patience varies by this share either way each time it's reset.
const PATIENCE_SPREAD := 0.3
## Share of its raft speed it circles at during a reset (backing off comes first).
const RESET_CIRCLE_SHARE := 0.5

var fighter: RaftEnemy
## +1 or -1: which way round the opponent's ball it circles.
var circle_sign := 1.0
## The current wind-up is a feint.
var feinting := false

var _patience_left := 0.0
var _reset_left := 0.0
var _pulse_left := 0.0
var _circling_now := false
var _flip_left := 0.0
var _rng: RandomNumberGenerator


func _init(p_fighter: RaftEnemy, rng: RandomNumberGenerator) -> void:
	fighter = p_fighter
	_rng = rng
	circle_sign = -1.0 if _rng.randf() < 0.5 else 1.0
	_flip_left = _rng.randf_range(CIRCLE_FLIP.x, CIRCLE_FLIP.y)
	_pulse_left = _rng.randf_range(PLANT_PAUSE.x, PLANT_PAUSE.y)
	restart_patience()


## What makes `target` worth striking right now, seen from `attacker` (NONE when he's set).
static func opening(attacker: RaftEnemy, target: RaftWalker) -> Opening:
	if target == null or not is_instance_valid(target) or target.airborne:
		return Opening.NONE
	var enemy := target as RaftEnemy
	if enemy != null:
		if enemy.state == RaftEnemy.State.RECOVER:
			return Opening.RECOVERING
		if enemy.state == RaftEnemy.State.WINDUP and enemy.windup_left() > attacker.windup_seconds():
			return Opening.OUTSPEEDS_WINDUP
	var hero_guard := target.guard as HeroGuard
	if hero_guard != null and hero_guard.rig != null and hero_guard.rig.sim.mode in [SwingSim.Mode.FLIGHT, SwingSim.Mode.REEL]:
		return Opening.BALL_OUT
	if target.stagger() >= OFF_BALANCE_STAGGER:
		return Opening.OFF_BALANCE
	if target.up().y < DRIVEN_DOWN_UP:
		return Opening.DRIVEN_DOWN
	var toward := RaftFrame.tangent(attacker.global_position - target.global_position, target.up())
	if toward != Vector3.ZERO and target.facing().dot(toward) < LOOKING_AWAY_FACING:
		return Opening.LOOKING_AWAY
	if target.is_jogging() and target.raft != null and target.raft.top_velocity().length() >= ROLLING_TOP_SPEED:
		return Opening.ROLLING
	return Opening.NONE


func tick(delta: float) -> void:
	_reset_left = maxf(_reset_left - delta, 0.0)
	_flip_left -= delta
	if _flip_left <= 0.0:
		circle_sign = -circle_sign
		_flip_left = _rng.randf_range(CIRCLE_FLIP.x, CIRCLE_FLIP.y)
	_pulse_left -= delta
	if _pulse_left <= 0.0:
		_circling_now = not _circling_now
		var span := CIRCLE_PULSE if _circling_now else PLANT_PAUSE
		_pulse_left = _rng.randf_range(span.x, span.y)


## Counts its patience down while it has something in reach and is waiting.
func wait(delta: float) -> void:
	_patience_left = maxf(_patience_left - delta, 0.0)


func restart_patience() -> void:
	var patience := fighter.archetype.patience
	_patience_left = patience * _rng.randf_range(1.0 - PATIENCE_SPREAD, 1.0 + PATIENCE_SPREAD)


func is_resetting() -> bool:
	return _reset_left > 0.0


## After an exchange: back off and square up again.
func start_reset() -> void:
	_reset_left = fighter.archetype.reset_seconds
	restart_patience()


## The shell-to-shell gap it wants right now.
func wanted_gap() -> float:
	return fighter.archetype.engage_gap + (RESET_EXTRA_GAP if is_resetting() else 0.0)


## Whether it commits a blow now: into an opening at once; otherwise once its patience is out and
## it isn't resetting.
func may_commit() -> bool:
	if opening(fighter, fighter.target) != Opening.NONE:
		return true
	return _patience_left <= 0.0 and not is_resetting()


func may_hack() -> bool:
	return _patience_left <= 0.0 and not is_resetting()


## Whether the wind-up it's starting is a feint: only a blow pressed without an opening, at its
## `feint_chance`. After a feint the real blow can come soon.
func decide_feint() -> void:
	feinting = opening(fighter, fighter.target) == Opening.NONE and _rng.randf() < fighter.archetype.feint_chance


## The feint ends partway through the wind-up; it drops back to its guard.
func feint_over(windup_left: float, windup_total: float) -> bool:
	return feinting and windup_left <= windup_total * (1.0 - FEINT_SHARE)


func end_feint() -> void:
	feinting = false
	_patience_left = AFTER_FEINT_PATIENCE


## Sideways along the gap, round its opponent's ball (horizontal, unit; zero when not circling).
func circle_direction(toward_opponent: Vector3) -> Vector3:
	var flat := Vector3(toward_opponent.x, 0.0, toward_opponent.z)
	if flat.length_squared() < 1e-8:
		return Vector3.ZERO
	return Vector3.UP.cross(flat.normalized()) * circle_sign


## Circling this tick at its ring distance (pulses: circle, plant, circle).
func is_circling() -> bool:
	return _circling_now or is_resetting()


func circle_speed() -> float:
	var share := fighter.archetype.circling * (RESET_CIRCLE_SHARE if is_resetting() else 1.0)
	return fighter.archetype.raft_speed * share
