class_name GrappleHold
extends Node
## A boxer's grab: for `HOLD_SECONDS` the held fighter is pinned just in front of him on their ball
## (it can't walk or roll away), then he throws it off: up and out, away from him. Striking him with
## the ball, or shoving him hard enough to stagger him, breaks the hold before the throw.

const HOLD_SECONDS := 0.7
const HOLD_DISTANCE := 0.7
const THROW_SPEED := 7.0
## Share of the throw that goes up off the ball (the rest away along the surface).
const THROW_LIFT := 0.55
const BREAK_STAGGER := 0.4

var boxer: RaftEnemy
var held: RaftWalker
var seconds_left := HOLD_SECONDS


static func grab(p_boxer: RaftEnemy, p_held: RaftWalker) -> GrappleHold:
	var hold := GrappleHold.new()
	hold.name = "GrappleHold"
	hold.boxer = p_boxer
	hold.held = p_held
	p_boxer.add_child(hold)
	EventBus.emit(GrappleStarted.new(p_boxer, p_held))
	return hold


func _enter_tree() -> void:
	EventBus.subscribe(BallHitFighter, _on_ball_hit)


func _exit_tree() -> void:
	EventBus.unsubscribe(BallHitFighter, _on_ball_hit)


func _physics_process(delta: float) -> void:
	tick(delta)


## One tick (public so tests can step it).
func tick(delta: float) -> void:
	if is_queued_for_deletion():
		return
	if not is_instance_valid(boxer) or boxer.is_out() or boxer.airborne or boxer.stagger() >= BREAK_STAGGER or not is_instance_valid(held) or held.airborne or held.raft != boxer.raft:
		_end(false)
		return
	seconds_left -= delta
	held.global_position = boxer.raft.surface_point(boxer.global_position + boxer.facing() * HOLD_DISTANCE, held.height)
	held.tangle(0.0, 0.1)
	if seconds_left <= 0.0:
		_throw()


func _throw() -> void:
	var away := RaftFrame.tangent(held.global_position - boxer.global_position, held.up())
	if away == Vector3.ZERO:
		away = boxer.facing()
	held.tangle(1.0, 0.0)
	held.push((away * (1.0 - THROW_LIFT) + held.up() * THROW_LIFT) * THROW_SPEED / held.mass())
	_end(true)


func _end(thrown: bool) -> void:
	if is_instance_valid(held):
		held.tangle(1.0, 0.0)
	EventBus.emit(GrappleEnded.new(boxer if is_instance_valid(boxer) else null, held if is_instance_valid(held) else null, thrown))
	queue_free()


func _on_ball_hit(event: BallHitFighter) -> void:
	if event.enemy == boxer:
		_end(false)
