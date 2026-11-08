extends GutTest
## Seeded generation is deterministic and layers scale the way the design asks.


func test_same_seed_gives_identical_spec() -> void:
	for preset in TrackGenerator.PRESETS:
		var first := TrackGenerator.preset(preset, 4242)
		var second := TrackGenerator.preset(preset, 4242)
		assert_eq(first.canonical_json(), second.canonical_json(), "spec for %s" % preset)
		assert_eq(first.spec_hash(), second.spec_hash(), "hash for %s" % preset)


func test_different_seeds_give_different_specs() -> void:
	for preset in TrackGenerator.PRESETS:
		var first := TrackGenerator.preset(preset, 1)
		var second := TrackGenerator.preset(preset, 2)
		assert_ne(first.spec_hash(), second.spec_hash(), "seeds differ for %s" % preset)


func test_added_layers_are_deterministic_too() -> void:
	var first := TrackGenerator.preset(TrackGenerator.SPIRAL_DESCENT, 77)
	TrackGenerator.add_next_layer(first)
	TrackGenerator.add_next_layer(first)
	var second := TrackGenerator.preset(TrackGenerator.SPIRAL_DESCENT, 77)
	TrackGenerator.add_next_layer(second)
	TrackGenerator.add_next_layer(second)
	assert_eq(first.layers.size(), 3)
	assert_eq(first.canonical_json(), second.canonical_json())


func test_layer_scale_grows_by_the_layer_growth_factor() -> void:
	var spec := TrackGenerator.preset(TrackGenerator.GENTLE_ROAD, 9, 1.0)
	TrackGenerator.add_next_layer(spec)
	TrackGenerator.add_next_layer(spec)
	assert_almost_eq(spec.layers[0].scale, 1.0, 1e-5)
	assert_almost_eq(spec.layers[1].scale, 1.2, 1e-5)
	assert_almost_eq(spec.layers[2].scale, 1.44, 1e-5)


func test_ball_scale_scales_every_layer() -> void:
	var spec := TrackGenerator.preset(TrackGenerator.GENTLE_ROAD, 9, 2.0)
	TrackGenerator.add_next_layer(spec)
	assert_almost_eq(spec.layers[0].scale, 2.0, 1e-5)
	assert_almost_eq(spec.layers[1].scale, 2.4, 1e-5)


func test_explicit_layer_scale_is_kept() -> void:
	var spec := TrackSpec.new()
	var layer := TrackLayer.new()
	layer.scale = 3.0
	spec.add_layer(layer)
	assert_almost_eq(spec.layers[0].scale, 3.0, 1e-5)


func test_each_preset_uses_its_intended_profile() -> void:
	assert_eq(TrackGenerator.preset(TrackGenerator.GENTLE_ROAD, 1).layers[0].profile_kind, TrackLayer.ROAD)
	assert_eq(TrackGenerator.preset(TrackGenerator.SPIRAL_DESCENT, 1).layers[0].profile_kind, TrackLayer.CHANNEL)
	assert_eq(TrackGenerator.preset(TrackGenerator.HALF_PIPE, 1).layers[0].profile_kind, TrackLayer.HALFPIPE)
	var bowl_layer := TrackGenerator.preset(TrackGenerator.BOWL, 1).layers[0]
	assert_eq(bowl_layer.segments[bowl_layer.segments.size() - 1].kind, TrackSegmentSpec.BOWL)
	assert_eq(TrackGenerator.preset(TrackGenerator.INTERWEAVE, 1).layers.size(), 2)
