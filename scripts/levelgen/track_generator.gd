class_name TrackGenerator
extends RefCounted
## Seeded recipes that compose segment primitives into layers, and presets that stack them. Same seed, same spec.
## Lengths are in ball diameters; TrackLayer.scale does the world scaling.

const GENTLE_ROAD := &"gentle_road"
const SPIRAL_DESCENT := &"spiral_descent"
const HALF_PIPE := &"half_pipe"
const BOWL := &"bowl"
const RAIL_RUN := &"rail_run"
const INTERWEAVE := &"interweave"

const PRESETS: Array[StringName] = [GENTLE_ROAD, SPIRAL_DESCENT, HALF_PIPE, BOWL, INTERWEAVE]
const LAYER_RECIPE_CYCLE: Array[StringName] = [GENTLE_ROAD, RAIL_RUN, HALF_PIPE, SPIRAL_DESCENT]
const PLACEMENT_ATTEMPTS := 24
const CROSSING_RUN_DIAMETERS := 14.0


static func preset(preset_name: StringName, rng_seed: int, ball_scale: float = 1.0) -> TrackSpec:
	var spec := TrackSpec.new()
	spec.rng_seed = rng_seed
	spec.ball_scale = ball_scale
	match preset_name:
		INTERWEAVE:
			spec.add_layer(make_layer(SPIRAL_DESCENT, _rng_for(spec, 0, 0), spec.scale_for_layer(0)))
			add_interwoven_layer(spec, GENTLE_ROAD)
		_:
			spec.add_layer(make_layer(preset_name, _rng_for(spec, 0, 0), spec.scale_for_layer(0)))
	return spec


## Appends a layer built from the next recipe in the cycle, placed to cross the layers already in the spec.
static func add_next_layer(spec: TrackSpec) -> TrackLayer:
	if spec.layers.is_empty():
		return spec.add_layer(make_layer(LAYER_RECIPE_CYCLE[0], _rng_for(spec, 0, 0), spec.scale_for_layer(0)))
	var recipe := LAYER_RECIPE_CYCLE[spec.layers.size() % LAYER_RECIPE_CYCLE.size()]
	return add_interwoven_layer(spec, recipe)


## Tries successive crossings of the previous layer (over or under, either side) and keeps the first that clears every
## layer already placed. If none does, the last attempt is kept so the call always yields a layer.
static func add_interwoven_layer(spec: TrackSpec, recipe: StringName) -> TrackLayer:
	var index := spec.layers.size()
	var scale := spec.scale_for_layer(index)
	var existing_paths: Array[TrackPath] = []
	for layer in spec.layers:
		existing_paths.append(TrackPath.from_layer(layer))
	var anchor_layer := spec.layers[index - 1]
	var anchor_path := existing_paths[index - 1]
	var candidate: TrackLayer = null
	for attempt in PLACEMENT_ATTEMPTS:
		var rng := _rng_for(spec, index, attempt)
		candidate = make_layer(recipe, rng, scale)
		candidate.index = index
		_place_across(candidate, anchor_layer, anchor_path, rng)
		var candidate_path := TrackPath.from_layer(candidate)
		var conflicts := TrackClearance.within(candidate, candidate_path)
		for i in index:
			conflicts += TrackClearance.between(candidate, candidate_path, spec.layers[i], existing_paths[i])
		if conflicts == 0:
			break
	return spec.add_layer(candidate)


static func make_layer(recipe: StringName, rng: RandomNumberGenerator, scale: float) -> TrackLayer:
	var layer := TrackLayer.new()
	layer.scale = scale
	match recipe:
		SPIRAL_DESCENT:
			_fill_spiral_descent(layer, rng)
		HALF_PIPE:
			_fill_half_pipe(layer, rng)
		BOWL:
			_fill_bowl(layer, rng)
		RAIL_RUN:
			_fill_rail_run(layer, rng)
		_:
			_fill_gentle_road(layer, rng)
	return layer


static func _rng_for(spec: TrackSpec, layer_index: int, attempt: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = spec.rng_seed * 1000003 + layer_index * 7919 + attempt * 104729 + 17
	return rng


## Starts the layer a safe height over or under the anchor layer, heading across it, and prepends a level run so
## the crossing happens near the anchor point.
static func _place_across(layer: TrackLayer, anchor_layer: TrackLayer, anchor_path: TrackPath, rng: RandomNumberGenerator) -> void:
	var sample := int(rng.randf_range(0.25, 0.6) * (anchor_path.sample_count() - 1))
	var tangent := anchor_path.tangents[sample]
	var anchor_yaw := rad_to_deg(atan2(tangent.x, -tangent.z))
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	layer.yaw_deg = anchor_yaw + side * rng.randf_range(55.0, 120.0)
	var over := rng.randf() < 0.65
	var required := TrackClearance.wall_height(anchor_layer if over else layer) \
		+ (TrackClearance.SLAB_DIAMETERS + TrackClearance.BALL_HEADROOM_DIAMETERS) * (layer.scale if over else anchor_layer.scale)
	var vertical := (required + 0.8 * layer.scale) * (1.0 if over else -1.0)
	var run := CROSSING_RUN_DIAMETERS * layer.scale
	var heading := Vector3(sin(deg_to_rad(layer.yaw_deg)), 0.0, -cos(deg_to_rad(layer.yaw_deg)))
	layer.origin = anchor_path.positions[sample] - heading * run + Vector3.UP * vertical
	layer.segments.push_front(TrackSegmentSpec.line(CROSSING_RUN_DIAMETERS * 2.0, 1.5))


static func _random_sign(rng: RandomNumberGenerator) -> float:
	return 1.0 if rng.randf() < 0.5 else -1.0


## Radius (diameters) that keeps the inside edge of a track `half_width` diameters wide from folding over.
static func _safe_radius(half_width: float, wanted: float) -> float:
	return maxf(wanted, half_width * 1.6 + 1.0)


static func _sine_amplitude_cap(length: float, periods: float, wanted: float) -> float:
	var wavenumber := TAU * periods / length
	return minf(wanted, 0.22 / (wavenumber * wavenumber))


static func _use_profile(layer: TrackLayer, kind: StringName) -> float:
	layer.profile_kind = kind
	layer.profile_params = TrackProfile.default_params(kind)
	return TrackProfile.half_width(kind, layer.profile_params, 1.0)


static func _fill_gentle_road(layer: TrackLayer, rng: RandomNumberGenerator) -> void:
	var half_width := _use_profile(layer, TrackLayer.ROAD)
	layer.add_segment(TrackSegmentSpec.line(12.0, 4.0))
	for i in rng.randi_range(5, 8):
		match rng.randi_range(0, 4):
			0:
				layer.add_segment(TrackSegmentSpec.line(rng.randf_range(8.0, 18.0), rng.randf_range(3.0, 6.0)))
			1:
				var turn := _random_sign(rng) * rng.randf_range(45.0, 120.0)
				layer.add_segment(TrackSegmentSpec.arc(_safe_radius(half_width, rng.randf_range(8.0, 14.0)), turn, rng.randf_range(3.0, 5.0), rng.randf_range(8.0, 14.0)))
			2:
				var length := rng.randf_range(30.0, 44.0)
				var periods := float(rng.randi_range(1, 2)) + 0.0
				layer.add_segment(TrackSegmentSpec.sine(length, _sine_amplitude_cap(length, periods, rng.randf_range(1.5, 3.0)), periods, rng.randf_range(3.5, 5.0), rng.randf_range(8.0, 14.0)))
			3:
				layer.add_segment(TrackSegmentSpec.hill(rng.randf_range(14.0, 22.0), rng.randf_range(1.0, 2.5) * _random_sign(rng), rng.randf_range(4.0, 6.0)))
			4:
				layer.add_segment(TrackSegmentSpec.line(4.0, 3.0))
				layer.add_segment(TrackSegmentSpec.stairs(rng.randi_range(4, 7), 1.6, rng.randf_range(0.2, 0.3)))
				layer.add_segment(TrackSegmentSpec.line(4.0, 3.0))
	layer.add_segment(TrackSegmentSpec.line(10.0, 3.0))


static func _fill_spiral_descent(layer: TrackLayer, rng: RandomNumberGenerator) -> void:
	var half_width := _use_profile(layer, TrackLayer.CHANNEL)
	var turn := _random_sign(rng)
	var start_radius := _safe_radius(half_width, rng.randf_range(10.0, 13.0))
	layer.add_segment(TrackSegmentSpec.line(8.0, 6.0))
	layer.add_segment(TrackSegmentSpec.helix(start_radius, _safe_radius(half_width, start_radius * rng.randf_range(0.6, 0.85)),
			turn * rng.randf_range(1.5, 2.5), rng.randf_range(7.5, 9.0), rng.randf_range(18.0, 24.0)))
	layer.add_segment(TrackSegmentSpec.line(6.0, 5.0))
	layer.add_segment(TrackSegmentSpec.arc(_safe_radius(half_width, 9.0), -turn * rng.randf_range(60.0, 110.0), 5.0, 14.0))
	layer.add_segment(TrackSegmentSpec.line(12.0, 4.0))


static func _fill_half_pipe(layer: TrackLayer, rng: RandomNumberGenerator) -> void:
	var half_width := _use_profile(layer, TrackLayer.HALFPIPE)
	layer.add_segment(TrackSegmentSpec.line(8.0, 8.0))
	var length := rng.randf_range(44.0, 60.0)
	var periods := float(rng.randi_range(2, 3))
	layer.add_segment(TrackSegmentSpec.sine(length, _sine_amplitude_cap(length, periods, rng.randf_range(2.0, 3.5)), periods, 7.0, rng.randf_range(25.0, 35.0)))
	layer.add_segment(TrackSegmentSpec.arc(_safe_radius(half_width, 10.0), _random_sign(rng) * rng.randf_range(70.0, 110.0), 6.0, 28.0))
	layer.add_segment(TrackSegmentSpec.line(6.0, 6.0))
	layer.add_segment(TrackSegmentSpec.hill(rng.randf_range(18.0, 26.0), rng.randf_range(1.0, 2.0), 6.0))
	layer.add_segment(TrackSegmentSpec.line(12.0, 4.0))


static func _fill_bowl(layer: TrackLayer, rng: RandomNumberGenerator) -> void:
	var half_width := _use_profile(layer, TrackLayer.ROAD)
	layer.add_segment(TrackSegmentSpec.line(16.0, 7.0))
	layer.add_segment(TrackSegmentSpec.arc(_safe_radius(half_width, rng.randf_range(9.0, 12.0)), _random_sign(rng) * rng.randf_range(40.0, 90.0), 6.0, 12.0))
	layer.add_segment(TrackSegmentSpec.line(10.0, 5.0))
	layer.add_segment(TrackSegmentSpec.bowl(rng.randf_range(8.0, 11.0), rng.randf_range(2.6, 3.4), 2.0))


static func _fill_rail_run(layer: TrackLayer, rng: RandomNumberGenerator) -> void:
	_use_profile(layer, TrackLayer.RAILS)
	layer.add_segment(TrackSegmentSpec.line(10.0, 7.0))
	layer.add_segment(TrackSegmentSpec.arc(rng.randf_range(14.0, 20.0), _random_sign(rng) * rng.randf_range(40.0, 90.0), 6.0, 8.0))
	var length := rng.randf_range(36.0, 48.0)
	layer.add_segment(TrackSegmentSpec.sine(length, _sine_amplitude_cap(length, 1.0, rng.randf_range(2.0, 3.0)), 1.0, 6.0, 6.0))
	layer.add_segment(TrackSegmentSpec.line(12.0, 5.0))
