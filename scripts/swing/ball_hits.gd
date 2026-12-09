class_name BallHits
extends Node
## The wrecking ball pushes what it touches. Each tick the ball (with its spikes) is tested against
## every enemy's body capsule and every raft but the hero's own:
## - touching at any speed pushes the other body out of the ball and hands over the ball's closing
##   momentum (ball mass against the other's mass), so a slow drag shoves and a fast swing launches;
## - a fighter hit at `HIT_SPEED` or more is a hit (`BallHitFighter`, once per `COOLDOWN_SECONDS`), with
##   some lift; a shield facing the ball (inside its arc) cuts the push to `block_share`;
## - a hit that isn't blocked wounds the zone it lands on (`RaftWalker.take_hit`);
## - a hit while the hero is in the air from her own raft is a flourish.

const BALL_MASS := 2.4
const RESTITUTION := 0.3
const LIFT_SHARE := 0.25
const HIT_SPEED := 2.0
const COOLDOWN_SECONDS := 0.3
## Share of a hit that comes back on the hero: braced, or jogging / on the move.
const RECOIL_BRACED := 0.05
const RECOIL_UNBRACED := 0.3
## An enemy reacts (`RaftEnemy.react_to_ball`) to a ball this close and closing at least this fast.
const THREAT_RANGE := 3.0
const THREAT_SPEED := 6.0

var rig: WreckingRig
var hero: RaftWalker
var home_raft: RaftFrame

var _cooldowns := {}


func watch(p_rig: WreckingRig, p_hero: RaftWalker, p_home_raft: RaftFrame) -> void:
	rig = p_rig
	hero = p_hero
	home_raft = p_home_raft


func _physics_process(delta: float) -> void:
	if rig == null or not rig.equipped:
		return
	check(delta)


## One tick (public so tests can drive it).
func check(delta: float) -> void:
	for id in _cooldowns.keys():
		_cooldowns[id] = float(_cooldowns[id]) - delta
		if _cooldowns[id] <= 0.0:
			_cooldowns.erase(id)
	for node in get_tree().get_nodes_in_group(RaftEnemy.GROUP):
		var enemy := node as RaftEnemy
		if enemy != null and not enemy.is_out():
			_warn(enemy)
			_touch_fighter(enemy)
	for node in get_tree().get_nodes_in_group(RaftFrame.GROUP):
		var raft := node as RaftFrame
		if raft != null and raft != home_raft:
			_touch_raft(raft)


func _warn(enemy: RaftEnemy) -> void:
	var ball := rig.sim.ball_position
	var chest := enemy.global_position + enemy.up() * enemy.body_height() * 0.6
	var toward := chest - ball
	if toward.length() > THREAT_RANGE or toward.length() < 1e-4:
		return
	if rig.sim.ball_velocity.dot(toward.normalized()) >= THREAT_SPEED:
		enemy.react_to_ball(ball)


func _touch_fighter(enemy: RaftEnemy) -> void:
	var ball := rig.sim.ball_position
	var segment := enemy.body_segment()
	var closest := Geometry3D.get_closest_point_to_segment(ball, segment[0], segment[1])
	var distance := closest.distance_to(ball)
	var overlap := rig.contact_radius() + enemy.body_radius() - distance
	if overlap <= 0.0 or distance < 1e-5:
		return
	var normal := (closest - ball) / distance
	if not enemy.airborne:
		var out_along_surface := RaftFrame.tangent(normal, enemy.up())
		enemy.global_position = enemy.raft.surface_point(enemy.global_position + out_along_surface * overlap, enemy.height)
	var closing := (rig.sim.ball_velocity - enemy.velocity).dot(normal)
	if closing <= 0.0:
		return
	var share := BALL_MASS * (1.0 + RESTITUTION) / (BALL_MASS + enemy.mass())
	var change := normal * closing * share
	var is_hit := closing >= HIT_SPEED
	if is_hit and enemy.try_catch_chain(rig, ball):
		return
	if is_hit:
		change += enemy.up() * change.length() * LIFT_SHARE
	var blocked := is_blocked(enemy, ball)
	if blocked:
		change *= enemy.archetype.block_share
	if is_hit and not blocked:
		enemy.take_hit(change, closest)
	else:
		enemy.push(change)
	if hero != null and is_hit:
		var recoil_share := RECOIL_BRACED if hero.is_braced() and not hero.is_jogging() else RECOIL_UNBRACED
		hero.push(-change * recoil_share * enemy.mass() / hero.mass())
	rig.sim.ball_velocity -= normal * closing * enemy.mass() * (1.0 + RESTITUTION) / (BALL_MASS + enemy.mass())
	if not is_hit or _cooldowns.has(enemy.get_instance_id()):
		return
	_cooldowns[enemy.get_instance_id()] = COOLDOWN_SECONDS
	var flourish := hero != null and hero.airborne and hero.takeoff_raft() == home_raft
	EventBus.emit(BallHitFighter.new(enemy, change, blocked, flourish))


func _touch_raft(raft: RaftFrame) -> void:
	var ball := rig.sim.ball_position
	var offset := raft.center() - ball
	var distance := offset.length()
	var overlap := raft.radius + rig.contact_radius() - distance
	if overlap <= 0.0 or distance < 1e-5:
		return
	var normal := offset / distance
	rig.sim.ball_position = ball - normal * overlap
	var closing := (rig.sim.ball_velocity - raft.velocity).dot(normal)
	if closing <= 0.0:
		return
	raft.push(normal * closing * BALL_MASS * (1.0 + RESTITUTION) / (BALL_MASS + raft.mass()))
	rig.sim.ball_velocity -= normal * closing * raft.mass() * (1.0 + RESTITUTION) / (BALL_MASS + raft.mass())


## Whether `enemy`'s shield faces a ball at `ball`.
static func is_blocked(enemy: RaftEnemy, ball: Vector3) -> bool:
	if enemy.archetype.block_arc_degrees <= 0.0:
		return false
	var toward_ball := RaftFrame.tangent(ball - enemy.global_position, enemy.up())
	if toward_ball == Vector3.ZERO:
		return false
	return enemy.facing().angle_to(toward_ball) <= deg_to_rad(enemy.archetype.block_arc_degrees * 0.5)
