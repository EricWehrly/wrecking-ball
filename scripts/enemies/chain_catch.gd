class_name ChainCatch
extends Node
## A scissor holding the hero's chain in his blade: each tick the chain is bound at his off hand,
## so the ball hangs there and can't be spun (`SwingSim.bind`). The hero hauling her hand away
## past slack pulls him toward her; pulled hard enough to stagger, he loses it. Otherwise he lets
## go after his archetype's `catch_seconds`, or when he leaves his feet or goes in.

## Share of the hand's speed away from the catch (past slack) that pulls him.
const YANK_SHARE := 0.9
## He loses the chain once a yank leaves him this staggered.
const FREE_STAGGER := 0.45

var enemy: RaftEnemy
var rig: WreckingRig
var seconds_left := 0.0

var _last_strain := 0.0


static func start(p_enemy: RaftEnemy, p_rig: WreckingRig) -> ChainCatch:
	var holding := ChainCatch.new()
	holding.name = "ChainCatch"
	holding.enemy = p_enemy
	holding.rig = p_rig
	holding.seconds_left = p_enemy.archetype.catch_seconds
	p_enemy.add_child(holding)
	p_rig.sim.bind(p_enemy.off_hand_position())
	holding._last_strain = p_rig.sim.bound_strain(p_rig.hand_position())
	EventBus.emit(ChainCaught.new(p_enemy))
	return holding


func _physics_process(delta: float) -> void:
	tick(delta)


## One tick (public so tests can step it).
func tick(delta: float) -> void:
	if rig == null or is_queued_for_deletion():
		return
	seconds_left -= delta
	if enemy == null or not is_instance_valid(enemy) or enemy.is_out() or enemy.airborne or seconds_left <= 0.0:
		_let_go(false)
		return
	var anchor := enemy.off_hand_position()
	rig.sim.bind(anchor)
	var hand := rig.hand_position()
	var strain := rig.sim.bound_strain(hand)
	var hauling := (strain - _last_strain) / delta if delta > 0.0 else 0.0
	_last_strain = strain
	if strain > 0.0 and hauling > 0.0:
		var toward_hand := RaftFrame.tangent(hand - enemy.global_position, enemy.up())
		enemy.push(toward_hand * hauling * YANK_SHARE / enemy.mass())
		if enemy.stagger() >= FREE_STAGGER:
			_let_go(true)


func _let_go(yanked: bool) -> void:
	rig.sim.release()
	EventBus.emit(ChainFreed.new(enemy if is_instance_valid(enemy) else null, yanked))
	queue_free()
