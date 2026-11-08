extends GutTest
## Centerline integration: each primitive ends where its maths says it should.


func _layer(scale: float, segments: Array[TrackSegmentSpec]) -> TrackLayer:
	var layer := TrackLayer.new()
	layer.scale = scale
	for segment in segments:
		layer.add_segment(segment)
	return layer


func _end(path: TrackPath) -> Vector3:
	return path.positions[path.sample_count() - 1]


func test_line_runs_its_length_along_negative_z() -> void:
	var path := TrackPath.from_layer(_layer(1.0, [TrackSegmentSpec.line(20.0, 0.0)]))
	assert_almost_eq(_end(path).z, -20.0, 1e-3)
	assert_almost_eq(_end(path).x, 0.0, 1e-3)
	assert_almost_eq(_end(path).y, 0.0, 1e-3)


func test_line_length_scales_with_the_layer() -> void:
	var path := TrackPath.from_layer(_layer(1.44, [TrackSegmentSpec.line(20.0, 0.0)]))
	assert_almost_eq(_end(path).z, -28.8, 1e-3)


func test_descent_lowers_the_end_by_the_slope() -> void:
	var path := TrackPath.from_layer(_layer(1.0, [TrackSegmentSpec.line(20.0, 10.0)]))
	var full_drop := 20.0 * tan(deg_to_rad(10.0))
	assert_between(-_end(path).y, full_drop - 0.4, full_drop, "pitch eases in from level, so a little under the full slope")


func test_quarter_arc_to_the_right_ends_a_radius_over_and_a_radius_ahead() -> void:
	var path := TrackPath.from_layer(_layer(1.0, [TrackSegmentSpec.arc(6.0, 90.0, 0.0, 0.0)]))
	assert_almost_eq(_end(path).x, 6.0, 0.01)
	assert_almost_eq(_end(path).z, -6.0, 0.01)
	assert_almost_eq(path.tangents[path.sample_count() - 1].x, 1.0, 1e-3, "now heading +X")


func test_negative_arc_turns_left() -> void:
	var path := TrackPath.from_layer(_layer(1.0, [TrackSegmentSpec.arc(6.0, -90.0, 0.0, 0.0)]))
	assert_almost_eq(_end(path).x, -6.0, 0.01)


func test_layer_yaw_rotates_the_whole_path() -> void:
	var layer := _layer(1.0, [TrackSegmentSpec.line(10.0, 0.0)])
	layer.yaw_deg = 90.0
	var path := TrackPath.from_layer(layer)
	assert_almost_eq(_end(path).x, 10.0, 1e-3)
	assert_almost_eq(_end(path).z, 0.0, 1e-3)


func test_full_helix_turn_closes_horizontally_and_drops() -> void:
	var path := TrackPath.from_layer(_layer(1.0, [TrackSegmentSpec.helix(8.0, 8.0, 1.0, 10.0, 0.0)]))
	var end := _end(path)
	assert_lt(Vector2(end.x, end.z).length(), 0.05, "one turn returns to the start in plan")
	assert_almost_eq(-end.y, TAU * 8.0 * tan(deg_to_rad(10.0)), 0.4, "pitch eases in from level")


func test_shrinking_helix_still_completes_its_turns() -> void:
	var path := TrackPath.from_layer(_layer(1.0, [TrackSegmentSpec.helix(12.0, 6.0, 1.0, 8.0, 0.0)]))
	var end := _end(path)
	var heading := path.tangents[path.sample_count() - 1]
	assert_almost_eq(Vector2(heading.x, heading.z).normalized().dot(Vector2(0, -1)), 1.0, 0.01, "back to the start heading")
	assert_lt(Vector2(end.x, end.z).length(), 12.0, "a spiral inward does not wander out")


func test_whole_sine_periods_return_to_the_start_heading_and_axis() -> void:
	var path := TrackPath.from_layer(_layer(1.0, [TrackSegmentSpec.sine(40.0, 2.0, 2.0, 0.0, 0.0)]))
	var end := _end(path)
	assert_almost_eq(end.x, 0.0, 0.15, "near-zero net sideways drift")
	assert_almost_eq(path.tangents[path.sample_count() - 1].x, 0.0, 1e-3)
	var left := 0.0
	var right := 0.0
	for position in path.positions:
		left = minf(left, position.x)
		right = maxf(right, position.x)
	assert_between(right, 0.8, 2.5, "weaves right")
	assert_between(left, -2.5, -0.8, "and left of the start line")


func test_hill_returns_to_its_starting_height_and_peaks_at_the_requested_height() -> void:
	var path := TrackPath.from_layer(_layer(1.0, [TrackSegmentSpec.hill(20.0, 3.0, 0.0)]))
	assert_almost_eq(_end(path).y, 0.0, 0.05)
	var peak := 0.0
	for position in path.positions:
		peak = maxf(peak, position.y)
	assert_almost_eq(peak, 3.0, 0.1)


func test_dip_goes_below_the_start() -> void:
	var path := TrackPath.from_layer(_layer(1.0, [TrackSegmentSpec.hill(20.0, -2.0, 0.0)]))
	var low := 0.0
	for position in path.positions:
		low = minf(low, position.y)
	assert_almost_eq(low, -2.0, 0.1)


func test_stairs_drop_by_steps_times_riser_with_flat_treads() -> void:
	var path := TrackPath.from_layer(_layer(1.0, [TrackSegmentSpec.stairs(5, 1.5, 0.25)]))
	assert_almost_eq(_end(path).z, -7.5, 1e-3)
	assert_almost_eq(_end(path).y, -1.25, 1e-3)
	for i in range(1, path.sample_count(), 2):
		assert_almost_eq(path.drops[i], 0.25, 1e-5, "tread end sits one riser above the sloped centerline")
		assert_almost_eq(path.tangents[i].y, 0.0, 1e-5, "frames stay level so treads are flat")
		assert_eq(path.positions[i], path.positions[i + 1], "riser repeats the position")


func test_bowl_ends_the_path_and_sits_ahead_of_it() -> void:
	var path := TrackPath.from_layer(_layer(1.0, [TrackSegmentSpec.line(10.0, 0.0), TrackSegmentSpec.bowl(8.0, 3.0, 2.0)]))
	assert_true(path.has_bowl())
	var center: Vector3 = path.bowl["bottom_center"]
	assert_almost_eq(center.z, -10.0 - 10.0, 1e-3, "lip outer edge touches the path end")
	assert_almost_eq(center.y, -3.0, 1e-3, "rim is level with the path")


func test_banking_leans_toward_the_inside_of_the_turn() -> void:
	var path := TrackPath.from_layer(_layer(1.0, [TrackSegmentSpec.line(8.0, 0.0), TrackSegmentSpec.arc(8.0, 90.0, 0.0, 20.0)]))
	var frame := path.frame_at(path.sample_count() / 2 + 10)
	assert_gt(frame.y.dot(Vector3.RIGHT.rotated(Vector3.UP, 0.0)), 0.1, "right turn: surface normal leans right")
	var left_path := TrackPath.from_layer(_layer(1.0, [TrackSegmentSpec.line(8.0, 0.0), TrackSegmentSpec.arc(8.0, -90.0, 0.0, 20.0)]))
	var left_frame := left_path.frame_at(left_path.sample_count() / 2 + 10)
	assert_lt(left_frame.y.dot(Vector3.RIGHT), -0.1)


func test_bank_is_continuous_between_segments() -> void:
	var path := TrackPath.from_layer(_layer(1.0, [TrackSegmentSpec.arc(8.0, 90.0, 0.0, 25.0), TrackSegmentSpec.line(10.0, 0.0)]))
	for i in range(1, path.sample_count()):
		assert_lt(absf(path.banks[i] - path.banks[i - 1]), deg_to_rad(8.0), "no bank jump at sample %d" % i)


func test_minimum_radius_is_enforced() -> void:
	var path := TrackPath.from_layer(_layer(1.0, [TrackSegmentSpec.arc(0.1, 90.0, 0.0, 0.0)]))
	assert_almost_eq(_end(path).x, TrackPath.MIN_RADIUS_DIAMETERS, 0.02)
