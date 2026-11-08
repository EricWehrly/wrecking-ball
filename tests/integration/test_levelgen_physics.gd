extends GutTest
## A ball dropped on a generated downhill track stays on it and rolls down it.

const BALL_SCENE := "res://scenes/ball/ball.tscn"
const GRAVITY_STRENGTH := 20.0
const TICKS := 420
const SAMPLE_EVERY := 6
const MAX_OFFSET_DIAMETERS := 2.2

var _original_scheme: ControlScheme
var _world: Node3D


func before_each() -> void:
	_original_scheme = InputManager.current_scheme
	InputManager.current_scheme = _original_scheme.duplicate_scheme()
	Gravity.reset()


func after_each() -> void:
	InputManager.current_scheme = _original_scheme
	Gravity.reset()


func _straight_spec(kind: StringName, descent_deg: float) -> TrackSpec:
	var spec := TrackSpec.new()
	var layer := TrackLayer.new()
	layer.profile_kind = kind
	layer.profile_params = TrackProfile.default_params(kind)
	layer.add_segment(TrackSegmentSpec.line(60.0, descent_deg))
	spec.add_layer(layer)
	return spec


## Rolls a ball down layer 0 with the world (and gravity) rotated by `orientation`.
## Returns {max_offset, progress, lowest_height_drop} measured in the track's own frame.
func _roll(spec: TrackSpec, orientation: Basis, ticks: int = TICKS) -> Dictionary:
	if is_instance_valid(_world):
		_world.free()
	_world = Node3D.new()
	_world.transform = Transform3D(orientation, Vector3.ZERO)
	add_child_autofree(_world)
	var assembly := TrackAssembly.build(spec)
	_world.add_child(assembly.root)
	var ball: Ball = load(BALL_SCENE).instantiate()
	_world.add_child(ball)
	ball.global_position = _world.to_global(assembly.spawn_transform(0).origin)
	ball.set_camera_basis(orientation)
	ball.set_gravity_override(GravityFrame.new(orientation * Vector3.DOWN, GRAVITY_STRENGTH), 0.0)
	ball.gravity_state.snap(ball.global_position)
	var path := assembly.paths[0]
	var start_local := _world.to_local(ball.global_position)
	var max_offset := 0.0
	var farthest_index := 0
	for tick in ticks:
		await get_tree().physics_frame
		if tick % SAMPLE_EVERY != 0:
			continue
		var nearest := _nearest_sample(path, _world.to_local(ball.global_position))
		max_offset = maxf(max_offset, nearest.distance)
		farthest_index = maxi(farthest_index, nearest.index)
	var end_local := _world.to_local(ball.global_position)
	return {
		"max_offset": max_offset,
		"progress": farthest_index / float(path.sample_count() - 1),
		"drop": start_local.y - end_local.y,
	}


func _nearest_sample(path: TrackPath, point: Vector3) -> Dictionary:
	var best_distance := INF
	var best_index := 0
	for i in path.sample_count():
		var distance := path.positions[i].distance_to(point)
		if distance < best_distance:
			best_distance = distance
			best_index = i
	return {"distance": best_distance, "index": best_index}


func _assert_stays_and_descends(result: Dictionary, label: String) -> void:
	assert_lt(result.max_offset, MAX_OFFSET_DIAMETERS, "%s: never strays from the track" % label)
	assert_gt(result.progress, 0.25, "%s: makes real progress along it" % label)
	assert_gt(result.drop, 2.0, "%s: ends well below where it started" % label)


func test_ball_stays_on_a_downhill_road() -> void:
	_assert_stays_and_descends(await _roll(_straight_spec(TrackLayer.ROAD, 6.0), Basis.IDENTITY), "road")


func test_ball_stays_in_a_downhill_channel() -> void:
	_assert_stays_and_descends(await _roll(_straight_spec(TrackLayer.CHANNEL, 6.0), Basis.IDENTITY), "channel")


func test_ball_stays_in_a_downhill_half_pipe() -> void:
	_assert_stays_and_descends(await _roll(_straight_spec(TrackLayer.HALFPIPE, 8.0), Basis.IDENTITY), "half-pipe")


func test_ball_stays_between_downhill_rails() -> void:
	_assert_stays_and_descends(await _roll(_straight_spec(TrackLayer.RAILS, 8.0), Basis.IDENTITY), "rails")


func test_ball_stays_in_a_steep_fast_channel() -> void:
	var result := await _roll(_straight_spec(TrackLayer.CHANNEL, 25.0), Basis.IDENTITY, 300)
	assert_lt(result.max_offset, MAX_OFFSET_DIAMETERS, "fast ball does not tunnel through the trimesh")
	assert_gt(result.progress, 0.5)


func test_ball_follows_a_spiral_descent() -> void:
	var spec := TrackGenerator.preset(TrackGenerator.SPIRAL_DESCENT, 12)
	_assert_stays_and_descends(await _roll(spec, Basis.IDENTITY, 600), "spiral")


func test_rotated_world_and_gravity_roll_the_same_way() -> void:
	var reference: Dictionary = await _roll(_straight_spec(TrackLayer.CHANNEL, 6.0), Basis.IDENTITY)
	for orientation in [Basis(Vector3.RIGHT, deg_to_rad(90.0)), Basis(Vector3(1, 1, 1).normalized(), deg_to_rad(120.0))]:
		var result: Dictionary = await _roll(_straight_spec(TrackLayer.CHANNEL, 6.0), orientation)
		_assert_stays_and_descends(result, "rotated %s" % str(orientation))
		assert_almost_eq(float(result.progress), float(reference.progress), 0.1, "same distance travelled for %s" % str(orientation))
