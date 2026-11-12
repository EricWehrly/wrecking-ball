class_name BallHits
extends Node
## The wrecking ball against the fighters: each tick, the ball sphere against every enemy's body
## capsule. A hit shoves the enemy by the ball's velocity times ball mass over the enemy's mass;
## a shield facing the ball (inside its arc) cuts that to `block_share`. A hit while the hero is in
## the air from her own raft is a flourish.

const BALL_MASS := 2.4
## Share of the ball's momentum a hit hands over (the ball keeps going).
const TRANSFER := 0.6
const LIFT_SHARE := 0.25
const MIN_SPEED := 2.0
const COOLDOWN_SECONDS := 0.3

var rig: WreckingRig
var hero: RaftWalker
var home_raft: RaftFrame

var _cooldowns := {}


func watch(p_rig: WreckingRig, p_hero: RaftWalker, p_home_raft: RaftFrame) -> void:
	rig = p_rig
	hero = p_hero
	home_raft = p_home_raft


func _physics_process(delta: float) -> void:
	if rig == null:
		return
	check(delta)


## One tick (public so tests can drive it).
func check(delta: float) -> void:
	for id in _cooldowns.keys():
		_cooldowns[id] = float(_cooldowns[id]) - delta
		if _cooldowns[id] <= 0.0:
			_cooldowns.erase(id)
	var ball := rig.sim.ball_position
	var ball_velocity := rig.sim.ball_velocity
	if ball_velocity.length() < MIN_SPEED:
		return
	for node in get_tree().get_nodes_in_group(RaftEnemy.GROUP):
		var enemy := node as RaftEnemy
		if enemy == null or enemy.is_out() or _cooldowns.has(enemy.get_instance_id()):
			continue
		var segment := enemy.body_segment()
		var closest := Geometry3D.get_closest_point_to_segment(ball, segment[0], segment[1])
		if closest.distance_to(ball) > rig.ball_radius + enemy.archetype.body_radius:
			continue
		_cooldowns[enemy.get_instance_id()] = COOLDOWN_SECONDS
		_hit(enemy, ball, ball_velocity)


func _hit(enemy: RaftEnemy, ball: Vector3, ball_velocity: Vector3) -> void:
	var change := ball_velocity * BALL_MASS * TRANSFER / enemy.mass()
	change += enemy.up() * change.length() * LIFT_SHARE
	var blocked := is_blocked(enemy, ball)
	if blocked:
		change *= enemy.archetype.block_share
	var flourish := hero != null and hero.airborne and hero.takeoff_raft() == home_raft
	enemy.push(change)
	EventBus.emit(BallHitFighter.new(enemy, change, blocked, flourish))


## Whether `enemy`'s shield faces a ball at `ball`.
static func is_blocked(enemy: RaftEnemy, ball: Vector3) -> bool:
	if enemy.archetype.block_arc_degrees <= 0.0:
		return false
	var toward_ball := RaftFrame.tangent(ball - enemy.global_position, enemy.up())
	if toward_ball == Vector3.ZERO:
		return false
	return enemy.facing().angle_to(toward_ball) <= deg_to_rad(enemy.archetype.block_arc_degrees * 0.5)
