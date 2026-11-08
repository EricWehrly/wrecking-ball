extends GutTest
## Radial up and height on the raft, and walking that stays on the shell.

var _raft: RaftFrame


func before_each() -> void:
	_raft = RaftFrame.new()
	_raft.radius = 6.0
	add_child_autofree(_raft)


func test_up_and_height_are_radial() -> void:
	var point := Vector3(0.0, 0.0, -8.0)
	assert_almost_eq(_raft.up_at(point), Vector3.FORWARD, Vector3.ONE * 1e-5)
	assert_almost_eq(_raft.height_at(point), 2.0, 1e-5)
	assert_almost_eq(_raft.surface_point(point, 0.5), Vector3(0.0, 0.0, -6.5), Vector3.ONE * 1e-5)


func test_upright_basis_stands_on_up_and_faces_forward() -> void:
	var basis := RaftFrame.upright_basis(Vector3.RIGHT, Vector3(0.3, 0.0, -1.0))
	assert_almost_eq(basis.y, Vector3.RIGHT, Vector3.ONE * 1e-5)
	assert_almost_eq(-basis.z, Vector3.FORWARD, Vector3.ONE * 1e-5)


func test_a_walker_circles_the_raft_without_leaving_the_shell() -> void:
	var walker := RaftWalker.new()
	add_child_autofree(walker)
	walker.place_on(_raft, Vector3.UP, Vector3.FORWARD)
	var max_error := 0.0
	for step in 600:
		walker.walk(Vector3(0.0, 0.0, -1.0), 1.0 / 60.0)
		max_error = maxf(max_error, absf(_raft.height_at(walker.global_position)))
	assert_lt(max_error, 1e-3, "stays at height 0")
	assert_almost_eq(walker.global_basis.y.dot(_raft.up_at(walker.global_position)), 1.0, 1e-4, "stands on the radial up")
	assert_gt(walker.global_position.distance_to(Vector3(0.0, 6.0, 0.0)), 6.0, "walked a long way round")
