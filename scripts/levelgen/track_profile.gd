class_name TrackProfile
extends RefCounted
## Cross-sections swept along a centerline. A profile is a list of closed rings in (right, up) space, counter-clockwise,
## already multiplied by the layer scale. Ring y = 0 is where the ball's contact surface sits on the centerline.

const FILLET_STEPS := 8
const RAIL_SIDES := 8

const DEFAULTS := {
	TrackLayer.ROAD: {"width": 4.0, "curb_height": 0.5, "curb_width": 0.6, "thickness": 0.5},
	TrackLayer.CHANNEL: {"width": 4.5, "wall_height": 2.5, "fillet": 1.5, "thickness": 0.5},
	TrackLayer.HALFPIPE: {"width": 6.0, "wall_height": 3.4, "thickness": 0.5},
	TrackLayer.RAILS: {"gap": 0.62, "rail_radius": 0.12, "tie_spacing": 3.0, "tie_height": 0.12},
}


static func default_params(kind: StringName) -> Dictionary:
	return (DEFAULTS[kind] as Dictionary).duplicate()


static func param(kind: StringName, params: Dictionary, key: String) -> float:
	return float(params.get(key, (DEFAULTS[kind] as Dictionary)[key]))


static func rings_for(kind: StringName, params: Dictionary, scale: float) -> Array[PackedVector2Array]:
	var rings: Array[PackedVector2Array] = []
	match kind:
		TrackLayer.ROAD:
			rings.append(road_ring(params, scale))
		TrackLayer.CHANNEL:
			rings.append(channel_ring(params, scale))
		TrackLayer.HALFPIPE:
			rings.append(halfpipe_ring(params, scale))
		TrackLayer.RAILS:
			rings.append_array(rail_rings(params, scale))
	return rings


## Overall lateral extent, used for clearance between layers.
static func half_width(kind: StringName, params: Dictionary, scale: float) -> float:
	match kind:
		TrackLayer.ROAD:
			return (param(kind, params, "width") * 0.5 + param(kind, params, "curb_width")) * scale
		TrackLayer.CHANNEL, TrackLayer.HALFPIPE:
			return (param(kind, params, "width") * 0.5 + param(kind, params, "thickness")) * scale
		TrackLayer.RAILS:
			return (param(kind, params, "gap") * 0.5 + param(kind, params, "rail_radius")) * scale
	return 0.0


## Height of the highest profile point above the contact surface, used for vertical clearance.
static func top_height(kind: StringName, params: Dictionary, scale: float) -> float:
	match kind:
		TrackLayer.ROAD:
			return param(kind, params, "curb_height") * scale
		TrackLayer.CHANNEL, TrackLayer.HALFPIPE:
			return param(kind, params, "wall_height") * scale
		TrackLayer.RAILS:
			return param(kind, params, "rail_radius") * scale
	return 0.0


static func road_ring(params: Dictionary, scale: float) -> PackedVector2Array:
	var width := param(TrackLayer.ROAD, params, "width") * scale
	var curb_height := param(TrackLayer.ROAD, params, "curb_height") * scale
	var curb_width := param(TrackLayer.ROAD, params, "curb_width") * scale
	var thickness := param(TrackLayer.ROAD, params, "thickness") * scale
	var half := width * 0.5
	var top := PackedVector2Array([
		Vector2(-half - curb_width, curb_height), Vector2(-half, curb_height), Vector2(-half, 0.0),
		Vector2(half, 0.0), Vector2(half, curb_height), Vector2(half + curb_width, curb_height),
	])
	return solid_from_top(top, thickness)


static func channel_ring(params: Dictionary, scale: float) -> PackedVector2Array:
	var width := param(TrackLayer.CHANNEL, params, "width") * scale
	var wall_height := param(TrackLayer.CHANNEL, params, "wall_height") * scale
	var fillet := minf(param(TrackLayer.CHANNEL, params, "fillet") * scale, width * 0.5)
	var thickness := param(TrackLayer.CHANNEL, params, "thickness") * scale
	return solid_from_top(u_top(width, wall_height, fillet), thickness)


## A half-pipe is a channel whose fillet consumes the whole floor.
static func halfpipe_ring(params: Dictionary, scale: float) -> PackedVector2Array:
	var width := param(TrackLayer.HALFPIPE, params, "width") * scale
	var wall_height := maxf(param(TrackLayer.HALFPIPE, params, "wall_height") * scale, width * 0.5)
	var thickness := param(TrackLayer.HALFPIPE, params, "thickness") * scale
	return solid_from_top(u_top(width, wall_height, width * 0.5), thickness)


static func rail_rings(params: Dictionary, scale: float) -> Array[PackedVector2Array]:
	var gap := param(TrackLayer.RAILS, params, "gap") * scale
	var radius := param(TrackLayer.RAILS, params, "rail_radius") * scale
	var rings: Array[PackedVector2Array] = []
	for side in [-1.0, 1.0]:
		var ring := PackedVector2Array()
		for i in RAIL_SIDES:
			var angle := TAU * i / RAIL_SIDES
			ring.append(Vector2(side * gap * 0.5 + radius * cos(angle), radius * sin(angle)))
		rings.append(ring)
	return rings


## Left-to-right top surface of a U: vertical walls, quarter-circle fillets, flat floor.
static func u_top(width: float, wall_height: float, fillet: float) -> PackedVector2Array:
	var half := width * 0.5
	var top := PackedVector2Array()
	top.append(Vector2(-half, wall_height))
	for i in range(FILLET_STEPS + 1):
		var angle := PI + (PI * 0.5) * i / FILLET_STEPS
		top.append(Vector2(-half + fillet + fillet * cos(angle), fillet + fillet * sin(angle)))
	for i in range(FILLET_STEPS + 1):
		var angle := PI * 1.5 + (PI * 0.5) * i / FILLET_STEPS
		top.append(Vector2(half - fillet + fillet * cos(angle), fillet + fillet * sin(angle)))
	top.append(Vector2(half, wall_height))
	return _without_repeats(top)


## Closes an upward-facing polyline (listed left to right) into a slab of `thickness`, counter-clockwise.
static func solid_from_top(top: PackedVector2Array, thickness: float) -> PackedVector2Array:
	var bottom := PackedVector2Array()
	var count := top.size()
	for i in count:
		var normal_in := Vector2.ZERO if i == 0 else _edge_normal(top[i - 1], top[i])
		var normal_out := Vector2.ZERO if i == count - 1 else _edge_normal(top[i], top[i + 1])
		var mean := normal_in + normal_out
		var normal := mean.normalized()
		var reach := 1.0 / maxf(normal.dot(normal_in if normal_in != Vector2.ZERO else normal_out), 0.4)
		bottom.append(top[i] - normal * reach * thickness)
	bottom = _without_repeats(bottom)
	var ring := PackedVector2Array()
	ring.append_array(bottom)
	for i in range(count - 1, -1, -1):
		ring.append(top[i])
	return _without_repeats(ring)


static func _edge_normal(from_point: Vector2, to_point: Vector2) -> Vector2:
	var direction := (to_point - from_point).normalized()
	return Vector2(-direction.y, direction.x)


static func _without_repeats(points: PackedVector2Array) -> PackedVector2Array:
	var cleaned := PackedVector2Array()
	for point in points:
		if cleaned.is_empty() or cleaned[cleaned.size() - 1].distance_to(point) > 1e-5:
			cleaned.append(point)
	if cleaned.size() > 1 and cleaned[0].distance_to(cleaned[cleaned.size() - 1]) <= 1e-5:
		cleaned.remove_at(cleaned.size() - 1)
	return cleaned
