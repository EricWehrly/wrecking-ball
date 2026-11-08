class_name TrackClearance
extends RefCounted
## Coarse overlap test between centerlines (and bowl footprints). A pair of points conflicts when they are close
## sideways and there is not enough vertical room for the lower layer's walls, the upper layer's slab and a ball.

const SAMPLE_STRIDE_DIAMETERS := 1.0
const LATERAL_MARGIN_DIAMETERS := 0.75
const SLAB_DIAMETERS := 0.6
const BALL_HEADROOM_DIAMETERS := 1.6
const SELF_SEPARATION_DIAMETERS := 10.0


static func half_width(layer: TrackLayer) -> float:
	return TrackProfile.half_width(layer.profile_kind, layer.profile_params, layer.scale)


static func wall_height(layer: TrackLayer) -> float:
	return TrackProfile.top_height(layer.profile_kind, layer.profile_params, layer.scale)


## Number of conflicting sample pairs between two different layers, plus bowl footprint hits.
static func between(layer_a: TrackLayer, path_a: TrackPath, layer_b: TrackLayer, path_b: TrackPath) -> int:
	var stride_a := _stride(layer_a)
	var stride_b := _stride(layer_b)
	var lateral_limit := half_width(layer_a) + half_width(layer_b) + LATERAL_MARGIN_DIAMETERS * maxf(layer_a.scale, layer_b.scale)
	var conflicts := 0
	for i in range(0, path_a.sample_count(), stride_a):
		for j in range(0, path_b.sample_count(), stride_b):
			if _points_conflict(layer_a, path_a.positions[i], layer_b, path_b.positions[j], lateral_limit):
				conflicts += 1
	conflicts += _bowl_hits(layer_b, path_b, layer_a, path_a)
	conflicts += _bowl_hits(layer_a, path_a, layer_b, path_b)
	return conflicts


## Conflicts between far-apart stretches of one layer (a spiral landing on its own earlier turn).
static func within(layer: TrackLayer, path: TrackPath) -> int:
	var stride := _stride(layer)
	var lateral_limit := 2.0 * half_width(layer) + LATERAL_MARGIN_DIAMETERS * layer.scale
	var separation := SELF_SEPARATION_DIAMETERS * layer.scale
	var along := _distance_along(path)
	var conflicts := 0
	for i in range(0, path.sample_count(), stride):
		for j in range(i + stride, path.sample_count(), stride):
			if along[j] - along[i] < separation:
				continue
			if _points_conflict(layer, path.positions[i], layer, path.positions[j], lateral_limit):
				conflicts += 1
	return conflicts


static func _stride(layer: TrackLayer) -> int:
	return maxi(roundi(SAMPLE_STRIDE_DIAMETERS / TrackPath.STEP_DIAMETERS), 1)


static func _distance_along(path: TrackPath) -> PackedFloat32Array:
	var along := PackedFloat32Array([0.0])
	for i in range(1, path.sample_count()):
		along.append(along[i - 1] + path.positions[i].distance_to(path.positions[i - 1]))
	return along


static func _points_conflict(layer_a: TrackLayer, point_a: Vector3, layer_b: TrackLayer, point_b: Vector3, lateral_limit: float) -> bool:
	var sideways := Vector2(point_a.x - point_b.x, point_a.z - point_b.z).length()
	if sideways >= lateral_limit:
		return false
	var a_is_higher := point_a.y >= point_b.y
	var upper := layer_a if a_is_higher else layer_b
	var lower := layer_b if a_is_higher else layer_a
	var required := wall_height(lower) + SLAB_DIAMETERS * upper.scale + BALL_HEADROOM_DIAMETERS * upper.scale
	return absf(point_a.y - point_b.y) < required


static func _bowl_hits(bowl_layer: TrackLayer, bowl_path: TrackPath, other_layer: TrackLayer, other_path: TrackPath) -> int:
	if not bowl_path.has_bowl():
		return 0
	var center: Vector3 = bowl_path.bowl["bottom_center"]
	var footprint: float = float(bowl_path.bowl["radius"]) + float(bowl_path.bowl["lip"]) + half_width(other_layer)
	var rim_height: float = center.y + float(bowl_path.bowl["depth"])
	var room := wall_height(other_layer) + (SLAB_DIAMETERS + BALL_HEADROOM_DIAMETERS) * other_layer.scale
	var hits := 0
	for i in range(0, other_path.sample_count(), _stride(other_layer)):
		var point := other_path.positions[i]
		if Vector2(point.x - center.x, point.z - center.z).length() < footprint \
				and point.y > center.y - room and point.y < rim_height + room:
			hits += 1
	return hits
