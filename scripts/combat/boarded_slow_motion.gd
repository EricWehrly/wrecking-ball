class_name BoardedSlowMotion
extends Node
## The hero's home advantage: when an enemy lands on her ball while she's standing on it, the world
## slows (`Engine.time_scale`) for a moment and eases back, timed in real seconds. Her own walking,
## hand and swing run on `hero_delta`, which undoes the slow, so she keeps full speed.

const WORLD_SCALE := 0.35
const HOLD_SECONDS := 0.8
const EASE_SECONDS := 0.5
## Real seconds after one slow before another boarding can start one.
const COOLDOWN_SECONDS := 4.0

## The slow in force now (1 = none). Static so the hero's systems can read it without a reference.
static var scale := 1.0

var hero: RaftWalker

var _left := 0.0
var _cooldown_left := 0.0


## The hero's tick length for a world tick of `delta`: full speed while the world is slowed.
static func hero_delta(delta: float) -> float:
	return delta / scale


func watch(p_hero: RaftWalker) -> void:
	hero = p_hero


func _enter_tree() -> void:
	EventBus.subscribe(RaftLanded, _on_landed)


func _exit_tree() -> void:
	EventBus.unsubscribe(RaftLanded, _on_landed)
	_apply(1.0)


func _process(delta: float) -> void:
	tick(delta / Engine.time_scale if Engine.time_scale > 0.0 else delta)


func is_slowed() -> bool:
	return _left > 0.0


## One real-time step (public so tests can drive it).
func tick(real_delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - real_delta, 0.0)
	if _left <= 0.0:
		return
	_left = maxf(_left - real_delta, 0.0)
	var easing := clampf(_left / EASE_SECONDS, 0.0, 1.0)
	_apply(lerpf(1.0, WORLD_SCALE, easing))


func _on_landed(event: RaftLanded) -> void:
	if hero == null or not event.boarded or event.walker == hero or _cooldown_left > 0.0:
		return
	if event.raft != hero.home_raft or hero.raft != hero.home_raft or hero.airborne:
		return
	_left = HOLD_SECONDS + EASE_SECONDS
	_cooldown_left = COOLDOWN_SECONDS
	_apply(WORLD_SCALE)


func _apply(world_scale: float) -> void:
	scale = world_scale
	Engine.time_scale = world_scale
