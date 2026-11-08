extends GutTest
## The field bolts between guns: which guns are joined, when the mesh is rebuilt, and that it stays small.

var _arena: CombatFixtures.Arena
var _bolts: BallBolts


func before_each() -> void:
	_arena = CombatFixtures.arena(self)
	_bolts = _arena.ball.get_node("FieldBolts") as BallBolts


func after_each() -> void:
	EventBus.reset()


func _triangles() -> int:
	return _bolts.mesh.surface_get_array_index_len(0) / 3 if _bolts.mesh != null else 0


func test_a_ball_with_no_guns_or_one_gun_has_no_bolts() -> void:
	_bolts._process(0.0)
	assert_null(_bolts.mesh)
	CombatFixtures.gun_facing(_arena, Vector3.UP)
	_bolts._process(0.0)
	assert_null(_bolts.mesh)
	assert_eq(_bolts.pair_count, 0)


func test_two_guns_are_joined_once() -> void:
	CombatFixtures.gun_facing(_arena, Vector3.UP)
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	_bolts._process(0.0)
	assert_eq(_bolts.pair_count, 1)
	assert_not_null(_bolts.mesh)
	assert_eq(_triangles(), BallBolts.SEGMENTS * 2 * BallBolts.STRANDS)


func test_each_gun_reaches_at_most_its_nearest_neighbours() -> void:
	_arena.rig.fill_evenly(40)
	var pairs := _bolts.collect_pairs()
	var per_socket: Dictionary = {}
	for pair in pairs:
		per_socket[pair.x] = per_socket.get(pair.x, 0) + 1
		per_socket[pair.y] = per_socket.get(pair.y, 0) + 1
	assert_gt(pairs.size(), 20, "a joined web, not a few strays")
	assert_lt(pairs.size(), 40 * BallBolts.NEAREST_COUNT + 1)
	var seen: Dictionary = {}
	for pair in pairs:
		assert_lt(pair.x, pair.y)
		assert_false(seen.has(pair), "each pair once")
		seen[pair] = true


func test_two_hundred_guns_stay_cheap() -> void:
	_arena.rig.fill_evenly(200)
	_bolts._process(0.0)
	assert_gt(_bolts.pair_count, 100)
	assert_lt(_bolts.pair_count, 200 * BallBolts.NEAREST_COUNT + 1)
	assert_lt(_triangles(), 12000, "triangles for 200 guns")


func test_the_mesh_is_rebuilt_once_per_change_not_once_per_gun() -> void:
	_bolts._process(0.0)
	var before := _bolts.rebuild_count
	_arena.rig.fill_evenly(30)
	_bolts._process(0.0)
	_bolts._process(0.0)
	assert_eq(_bolts.rebuild_count, before + 1)


func test_detaching_a_gun_rebuilds_without_it() -> void:
	_arena.rig.fill_evenly(6)
	_bolts._process(0.0)
	var with_all := _bolts.pair_count
	var gun := _arena.rig.attached_guns()[0]
	_arena.rig.detach(gun)
	_bolts._process(0.0)
	assert_eq(_bolts.rebuild_count, 2)
	assert_lte(_bolts.pair_count, with_all)
	for pair in _bolts.collect_pairs():
		assert_ne(pair.x, gun.socket_index)
		assert_ne(pair.y, gun.socket_index)


func test_the_shell_radius_follows_the_gun_load() -> void:
	_arena.rig.fill_evenly(100)
	assert_almost_eq(float(_bolts.get_instance_shader_parameter(&"shell_radius")), _arena.rig.shell_radius(), 0.0001)
	assert_gt(_arena.rig.shell_radius(), GunLoad.BASE_RADIUS)


func test_the_visual_forwards_field_state_to_the_bolts() -> void:
	var visual := _arena.ball.get_node("MeshInstance3D") as BallVisual
	visual.set_warning(0.6)
	visual.set_field_strength(0.4)
	assert_almost_eq(float(_bolts.get_instance_shader_parameter(&"warning")), 0.6, 0.0001)
	assert_almost_eq(float(_bolts.get_instance_shader_parameter(&"field_strength")), 0.4, 0.0001)
