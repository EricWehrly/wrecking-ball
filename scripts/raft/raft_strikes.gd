class_name RaftStrikes
extends Node
## Turns weapon hits on the raft into lost links. Link loss scales with impulse (speed times
## mass), so any weapon can call `apply_impact`; the wrecking ball's passes through the shell band
## feed it from `_physics_process`. A ball crossing the water surface splashes.

@export var min_strike_speed := 3.0
@export var strike_margin := 0.15
@export var water_level := -3.0
@export var heavy_hit_speed := 14.0
@export var ball_mass := 4.0
@export var impulse_per_link := 6.0
@export var max_links_per_hit := 80
@export var hit_interval := 0.1

var rig: WreckingRig
var raft: RaftFrame
var links: RaftLinks
var links_lost := 0

var _was_under_water := false
var _since_hit := 1.0


func watch(new_rig: WreckingRig, new_raft: RaftFrame, new_links: RaftLinks) -> void:
	rig = new_rig
	raft = new_raft
	links = new_links
	_was_under_water = rig.ball_position().y < water_level


## Links a hit of this impulse takes off (0 when too weak to snap anything).
func links_for_impulse(impulse: float) -> int:
	if impulse < impulse_per_link * 0.5:
		return 0
	return clampi(ceili(impulse / impulse_per_link), 1, max_links_per_hit)


## Any weapon's hit: `point` and `direction` in world space, `contact_radius` the weapon's reach
## around the point. Returns the links lost.
func apply_impact(point: Vector3, direction: Vector3, speed: float, mass: float, contact_radius: float) -> int:
	var budget := links_for_impulse(speed * mass)
	if budget == 0:
		return 0
	var kick := direction.normalized() * minf(speed, 30.0) * 0.6 if direction.length_squared() > 1e-8 else Vector3.ZERO
	var removed := links.strike(point, contact_radius, budget, kick)
	if removed.is_empty():
		return 0
	links_lost += removed.size()
	var center := Vector3.ZERO
	for removed_point in removed:
		center += removed_point
	center /= float(removed.size())
	var scene := get_tree().current_scene
	if scene != null:
		LinkSpray.spawn(scene, center, direction, raft.center(), clampi(removed.size() / 4, 4, 16))
		if speed >= heavy_hit_speed:
			ImpactFx.spawn(scene, center, raft.up_at(center), clampf(speed / 30.0, 0.3, 1.0))
	return removed.size()


func _physics_process(delta: float) -> void:
	if rig == null:
		return
	_since_hit += delta
	var ball := rig.ball_position()
	var speed := rig.sim.ball_speed()
	_check_raft(ball, speed)
	_check_water(ball, speed)


func _check_raft(ball: Vector3, speed: float) -> void:
	if speed < min_strike_speed or _since_hit < hit_interval:
		return
	if absf(raft.height_at(ball)) > rig.ball_radius + strike_margin + 0.3:
		return
	if apply_impact(ball, rig.sim.ball_velocity, speed, ball_mass, rig.ball_radius + strike_margin) > 0:
		_since_hit = 0.0


func _check_water(ball: Vector3, speed: float) -> void:
	var under := ball.y < water_level
	if under != _was_under_water and speed > 2.0:
		WaterSplash.spawn(get_tree().current_scene, Vector3(ball.x, water_level, ball.z), clampf(speed / 20.0, 0.2, 1.0))
	_was_under_water = under
