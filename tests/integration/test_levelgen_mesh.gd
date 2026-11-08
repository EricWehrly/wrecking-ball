extends GutTest
## Generated meshes are valid, repeatable, closed and carry matching collision.

const SEEDS: Array[int] = [1, 2, 3, 11, 90210]


func _straight_layer(kind: StringName, length: float = 12.0) -> TrackLayer:
	var layer := TrackLayer.new()
	layer.scale = 1.0
	layer.profile_kind = kind
	layer.profile_params = TrackProfile.default_params(kind)
	layer.add_segment(TrackSegmentSpec.line(length, 5.0))
	return layer


func _sweep_straight(kind: StringName) -> TrackMeshData:
	var layer := _straight_layer(kind)
	return TrackMeshBuilder.sweep(TrackPath.from_layer(layer), TrackProfile.rings_for(kind, layer.profile_params, layer.scale))


func test_every_profile_ring_is_a_simple_counter_clockwise_polygon() -> void:
	for kind in [TrackLayer.ROAD, TrackLayer.CHANNEL, TrackLayer.HALFPIPE, TrackLayer.RAILS]:
		var rings := TrackProfile.rings_for(kind, TrackProfile.default_params(kind), 1.0)
		assert_gt(rings.size(), 0, "%s has rings" % kind)
		for ring in rings:
			assert_gt(ring.size(), 3, "%s ring has points" % kind)
			assert_false(Geometry2D.triangulate_polygon(ring).is_empty(), "%s ring is a simple polygon" % kind)
			assert_gt(_signed_area(ring), 0.0, "%s ring is counter-clockwise" % kind)


func test_profile_width_scales_with_the_layer_scale() -> void:
	for kind in [TrackLayer.ROAD, TrackLayer.CHANNEL, TrackLayer.HALFPIPE, TrackLayer.RAILS]:
		var small := _width(TrackProfile.rings_for(kind, TrackProfile.default_params(kind), 1.0))
		var large := _width(TrackProfile.rings_for(kind, TrackProfile.default_params(kind), 1.2))
		assert_almost_eq(large / small, 1.2, 1e-4, "%s scales by 1.2" % kind)


func test_straight_sweeps_are_watertight() -> void:
	for kind in [TrackLayer.ROAD, TrackLayer.CHANNEL, TrackLayer.HALFPIPE, TrackLayer.RAILS]:
		var data := _sweep_straight(kind)
		assert_gt(data.triangle_count(), 50, "%s has faces" % kind)
		assert_eq(data.open_edge_count(), 0, "%s has no open edges" % kind)


func test_road_top_faces_up_and_underside_faces_down() -> void:
	var data := _sweep_straight(TrackLayer.ROAD)
	var up_area := 0.0
	var down_area := 0.0
	for i in range(0, data.vertices.size(), 3):
		var area := (data.vertices[i + 1] - data.vertices[i]).cross(data.vertices[i + 2] - data.vertices[i]).length() * 0.5
		if data.normals[i].y > 0.9:
			up_area += area
		elif data.normals[i].y < -0.9:
			down_area += area
	assert_gt(up_area, 40.0, "plenty of upward-facing surface to roll on")
	assert_gt(down_area, 40.0, "and an underside")


func test_normals_match_the_front_face_winding() -> void:
	var data := _sweep_straight(TrackLayer.CHANNEL)
	var disagreeing := 0
	for i in range(0, data.vertices.size(), 3):
		var geometric := (data.vertices[i + 2] - data.vertices[i]).cross(data.vertices[i + 1] - data.vertices[i]).normalized()
		if geometric.dot(data.normals[i]) < 0.99:
			disagreeing += 1
	assert_eq(disagreeing, 0, "every triangle's winding agrees with its stored normal")


func test_no_degenerate_triangles_in_any_preset_layer_or_seed() -> void:
	for preset in TrackGenerator.PRESETS:
		for rng_seed in SEEDS:
			var spec := TrackGenerator.preset(preset, rng_seed)
			var assembly := TrackAssembly.build(spec)
			assembly.root.free()
			for layer_index in assembly.layer_count():
				assert_eq(assembly.path_meshes[layer_index].degenerate_triangle_count(), 0, "%s seed %d layer %d" % [preset, rng_seed, layer_index])
				assert_eq(assembly.bowl_meshes[layer_index].degenerate_triangle_count(), 0, "%s seed %d bowl %d" % [preset, rng_seed, layer_index])


func test_all_vertices_are_finite() -> void:
	for preset in TrackGenerator.PRESETS:
		var assembly := TrackAssembly.build(TrackGenerator.preset(preset, 5))
		assembly.root.free()
		var all_finite := true
		for data in assembly.path_meshes + assembly.bowl_meshes:
			for vertex in data.vertices:
				all_finite = all_finite and is_finite(vertex.x) and is_finite(vertex.y) and is_finite(vertex.z)
		assert_true(all_finite, "every vertex finite in %s" % preset)


func test_same_seed_builds_identical_meshes() -> void:
	for preset in TrackGenerator.PRESETS:
		var first := TrackAssembly.build(TrackGenerator.preset(preset, 31337))
		var second := TrackAssembly.build(TrackGenerator.preset(preset, 31337))
		first.root.free()
		second.root.free()
		assert_eq(first.total_triangle_count(), second.total_triangle_count(), "triangle count for %s" % preset)
		for layer_index in first.layer_count():
			assert_eq(first.path_meshes[layer_index].content_hash(), second.path_meshes[layer_index].content_hash(), "mesh hash for %s layer %d" % [preset, layer_index])


func test_different_seeds_build_different_meshes() -> void:
	var first := TrackAssembly.build(TrackGenerator.preset(TrackGenerator.GENTLE_ROAD, 1))
	var second := TrackAssembly.build(TrackGenerator.preset(TrackGenerator.GENTLE_ROAD, 2))
	first.root.free()
	second.root.free()
	assert_ne(first.path_meshes[0].content_hash(), second.path_meshes[0].content_hash())


func test_each_layer_gets_a_trimesh_collision_matching_its_mesh() -> void:
	var assembly := TrackAssembly.build(TrackGenerator.preset(TrackGenerator.INTERWEAVE, 8))
	add_child_autofree(assembly.root)
	assert_eq(assembly.root.get_child_count(), 2)
	for layer_index in assembly.layer_count():
		var body: StaticBody3D = assembly.root.get_child(layer_index)
		var collision: CollisionShape3D = body.get_node("PathCollision")
		var shape := collision.shape as ConcavePolygonShape3D
		assert_not_null(shape, "concave trimesh for layer %d" % layer_index)
		assert_eq(shape.get_faces().size(), assembly.path_meshes[layer_index].vertices.size())
		assert_true(shape.backface_collision)


func test_bowl_is_a_closed_solid_with_a_floor_and_a_rim() -> void:
	var info := {"radius": 8.0, "depth": 3.0, "lip": 2.0, "bottom_center": Vector3(0, -3.0, 0)}
	var data := TrackMeshBuilder.bowl(info, 0.6)
	assert_eq(data.degenerate_triangle_count(), 0)
	assert_eq(data.open_edge_count(), 0, "revolved solid is watertight")
	var box := data.bounds()
	assert_almost_eq(box.size.x, 20.0, 0.2, "rim plus lip is the outer diameter")
	assert_almost_eq(box.position.y + box.size.y, 0.0, 1e-3, "lip top is level with the track end")


func test_bowl_grows_with_ball_scale() -> void:
	var small := TrackAssembly.build(TrackGenerator.preset(TrackGenerator.BOWL, 4, 1.0))
	var large := TrackAssembly.build(TrackGenerator.preset(TrackGenerator.BOWL, 4, 2.0))
	small.root.free()
	large.root.free()
	assert_almost_eq(large.bowl_meshes[0].bounds().size.x / small.bowl_meshes[0].bounds().size.x, 2.0, 0.01)


func test_stairs_surface_steps_down_in_flat_treads() -> void:
	var layer := _straight_layer(TrackLayer.ROAD)
	layer.segments.clear()
	layer.add_segment(TrackSegmentSpec.stairs(4, 1.6, 0.3))
	var rings := TrackProfile.rings_for(TrackLayer.ROAD, layer.profile_params, 1.0)
	var data := TrackMeshBuilder.sweep(TrackPath.from_layer(layer), rings)
	assert_eq(data.degenerate_triangle_count(), 0)
	var level_up_faces := 0
	var sloped_up_faces := 0
	for i in range(0, data.vertices.size(), 3):
		if data.normals[i].y > 0.5:
			if data.normals[i].y > 0.9999:
				level_up_faces += 1
			else:
				sloped_up_faces += 1
	assert_gt(level_up_faces, 0)
	assert_eq(sloped_up_faces, 0, "no ramp-like faces: only flat treads on top")


func test_rails_have_ties_under_them() -> void:
	var layer := _straight_layer(TrackLayer.RAILS, 30.0)
	var rings := TrackProfile.rings_for(TrackLayer.RAILS, layer.profile_params, 1.0)
	var bare := TrackMeshBuilder.sweep(TrackPath.from_layer(layer), rings)
	var spec := TrackSpec.new()
	spec.add_layer(layer)
	var tied := TrackAssembly.build(spec)
	tied.root.free()
	assert_gt(tied.path_meshes[0].triangle_count(), bare.triangle_count(), "ties add faces")
	assert_eq(tied.path_meshes[0].degenerate_triangle_count(), 0)


func _signed_area(ring: PackedVector2Array) -> float:
	var area := 0.0
	for i in ring.size():
		var next := ring[(i + 1) % ring.size()]
		area += ring[i].x * next.y - next.x * ring[i].y
	return area * 0.5


func _width(rings: Array[PackedVector2Array]) -> float:
	var low := INF
	var high := -INF
	for ring in rings:
		for point in ring:
			low = minf(low, point.x)
			high = maxf(high, point.x)
	return high - low
