extends GutTest

const STEP := 0.05
const MAX_STEPS := 80

var _host: Node3D


func before_each() -> void:
	_host = Node3D.new()
	add_child_autofree(_host)


func test_link_spray_spawns_under_parent_and_frees_itself() -> void:
	var spray := LinkSpray.spawn(_host, Vector3(0, 6, 0), Vector3(0.3, 1, 0), Vector3.ZERO, 20)
	assert_eq(spray.get_parent(), _host)
	assert_almost_eq(spray.global_position, Vector3(0, 6, 0), Vector3.ONE * 0.001)
	await _assert_frees_itself(spray as VfxOneShot)


func test_link_spray_links_drift_away_from_the_raft_centre() -> void:
	var spray := LinkSpray.spawn(_host, Vector3(0, 6, 0), Vector3.UP, Vector3.ZERO, 12) as LinkSpray
	for step in 20:
		spray.advance(STEP)
	var positions := spray.link_positions()
	assert_eq(positions.size(), 12)
	for index in positions.size():
		assert_gt(positions[index].length(), 6.0, "link %d moved outward" % index)


func test_impact_fx_frees_itself() -> void:
	var impact := ImpactFx.spawn(_host, Vector3(1, 2, 3), Vector3.RIGHT, 0.6)
	assert_eq(impact.get_parent(), _host)
	assert_true(impact.global_basis.y.is_equal_approx(Vector3.RIGHT), "aimed along the normal")
	await _assert_frees_itself(impact as VfxOneShot)


func test_water_splash_frees_itself() -> void:
	var splash := WaterSplash.spawn(_host, Vector3(4, -3, 0), 1.0)
	assert_eq(splash.get_parent(), _host)
	await _assert_frees_itself(splash as VfxOneShot)


func test_chain_rattle_frees_itself() -> void:
	var rattle := ChainRattle.spawn(_host, Vector3(0, 8, 0), Vector3(4, 7, 0))
	assert_eq(rattle.get_parent(), _host)
	await _assert_frees_itself(rattle as VfxOneShot)


func test_one_shot_frees_itself_on_real_frames() -> void:
	var rattle := ChainRattle.spawn(_host, Vector3.ZERO, Vector3.RIGHT) as VfxOneShot
	rattle.lifetime = 0.05
	await wait_until(_is_gone.bind(rattle), 2.0)
	assert_false(is_instance_valid(rattle))


func test_swing_trail_draws_only_when_fast() -> void:
	var ball := Node3D.new()
	_host.add_child(ball)
	var trail := SwingTrail.attach(ball)
	var ribbon := trail.get_node("Ribbon") as MeshInstance3D
	_move(trail, ball, Vector3(1, 0, 0), 10)
	assert_eq(ribbon.mesh.get_surface_count(), 0, "no trail at 1 m/s")
	_move(trail, ball, Vector3(25, 0, 0), 10)
	assert_gt(trail.strength(), 0.9)
	assert_eq(ribbon.mesh.get_surface_count(), 1, "trail at 25 m/s")
	assert_true(ribbon.top_level, "ribbon geometry is in world space")
	ball.queue_free()
	await wait_process_frames(2)
	assert_false(is_instance_valid(trail), "trail goes with its ball")


func _move(trail: SwingTrail, ball: Node3D, velocity: Vector3, frames: int) -> void:
	for frame in frames:
		ball.global_position += velocity * STEP
		trail._process(STEP)


func _assert_frees_itself(effect: VfxOneShot) -> void:
	for step in MAX_STEPS:
		if not is_instance_valid(effect) or effect.is_queued_for_deletion():
			break
		effect.advance(STEP)
	await wait_process_frames(2)
	assert_false(is_instance_valid(effect), "%s freed itself" % effect)


func _is_gone(effect: Variant) -> bool:
	return not is_instance_valid(effect)
