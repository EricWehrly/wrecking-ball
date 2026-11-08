class_name RaftStrikes
extends Node
## Turns the wrecking ball's passes through the raft into lost links: while the ball moves fast
## through the shell band, the links it touches are knocked out (mass lost on the struck side)
## and sprayed along its travel. A ball crossing the water surface splashes.

@export var min_strike_speed := 3.0
@export var strike_margin := 0.15
@export var water_level := -3.0
@export var heavy_hit_speed := 14.0

var rig: WreckingRig
var raft: RaftFrame
var links: RaftLinks
var links_lost := 0

var _was_under_water := false


func watch(new_rig: WreckingRig, new_raft: RaftFrame, new_links: RaftLinks) -> void:
	rig = new_rig
	raft = new_raft
	links = new_links
	_was_under_water = rig.ball_position().y < water_level


func _physics_process(_delta: float) -> void:
	if rig == null:
		return
	var ball := rig.ball_position()
	var speed := rig.sim.ball_speed()
	_check_raft(ball, speed)
	_check_water(ball, speed)


func _check_raft(ball: Vector3, speed: float) -> void:
	if speed < min_strike_speed:
		return
	if absf(raft.height_at(ball)) > rig.ball_radius + strike_margin + 0.3:
		return
	var removed := links.strike(ball, rig.ball_radius + strike_margin)
	if removed.is_empty():
		return
	links_lost += removed.size()
	var center := Vector3.ZERO
	for point in removed:
		center += point
	center /= float(removed.size())
	var travel := rig.sim.ball_velocity.normalized()
	LinkSpray.spawn(get_tree().current_scene, center, travel, raft.center(), clampi(removed.size() * 3, 6, 48))
	if speed >= heavy_hit_speed:
		ImpactFx.spawn(get_tree().current_scene, center, raft.up_at(center), clampf(speed / 30.0, 0.3, 1.0))


func _check_water(ball: Vector3, speed: float) -> void:
	var under := ball.y < water_level
	if under != _was_under_water and speed > 2.0:
		WaterSplash.spawn(get_tree().current_scene, Vector3(ball.x, water_level, ball.z), clampf(speed / 20.0, 0.2, 1.0))
	_was_under_water = under
