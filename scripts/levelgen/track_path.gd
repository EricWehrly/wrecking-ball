class_name TrackPath
extends RefCounted
## A layer's centerline: samples of position, tangent, bank and a vertical surface drop (stairs), integrated from the
## layer's segments. Everything is parametrised by horizontal distance: each segment supplies yaw, pitch and bank as
## closed-form functions of how far along it we are, and the integrator walks them in fixed steps.

const STEP_DIAMETERS := 0.5
const PITCH_BLEND_DIAMETERS := 3.0
const BANK_BLEND_DIAMETERS := 3.0
const MIN_RADIUS_DIAMETERS := 1.0

var positions: PackedVector3Array = PackedVector3Array()
var tangents: PackedVector3Array = PackedVector3Array()
var banks: PackedFloat32Array = PackedFloat32Array()
var drops: PackedFloat32Array = PackedFloat32Array()
## Sample index at which each segment ends (the bowl segment, which adds no samples, repeats the last index).
var segment_end_indices: PackedInt32Array = PackedInt32Array()
## Empty, or {bottom_center: Vector3, radius: float, depth: float, lip: float, heading: Vector3} in world units.
var bowl: Dictionary = {}


class Cursor:
	extends RefCounted
	var position: Vector3 = Vector3.ZERO
	var yaw: float = 0.0
	var pitch: float = 0.0
	var bank: float = 0.0


static func from_layer(layer: TrackLayer) -> TrackPath:
	var path := TrackPath.new()
	var cursor := Cursor.new()
	cursor.position = layer.origin
	cursor.yaw = deg_to_rad(layer.yaw_deg)
	path._push_sample(cursor.position, _direction(cursor.yaw, 0.0), 0.0, 0.0)
	for segment in layer.segments:
		match segment.kind:
			TrackSegmentSpec.BOWL:
				path._place_bowl(segment, layer.scale, cursor)
			TrackSegmentSpec.STAIRS:
				path._append_stairs(segment, layer.scale, cursor)
			_:
				path._append_curve(segment, layer.scale, cursor)
		path.segment_end_indices.append(path.positions.size() - 1)
	return path


func sample_count() -> int:
	return positions.size()


func has_bowl() -> bool:
	return not bowl.is_empty()


func length() -> float:
	var total := 0.0
	for i in range(1, positions.size()):
		total += positions[i].distance_to(positions[i - 1])
	return total


## Cross-section axes at a sample: x = right, y = up (banked), z = backward, so a ring built from (x, y) faces along -z.
func frame_at(sample_index: int) -> Basis:
	var tangent := tangents[sample_index]
	var right := tangent.cross(Vector3.UP)
	if right.length_squared() < 1e-8:
		right = Vector3.RIGHT
	right = right.normalized()
	var up := right.cross(tangent).normalized()
	var bank := banks[sample_index]
	var banked_right := right * cos(bank) - up * sin(bank)
	var banked_up := up * cos(bank) + right * sin(bank)
	return Basis(banked_right, banked_up, -tangent)


static func segment_length(segment: TrackSegmentSpec, scale: float) -> float:
	match segment.kind:
		TrackSegmentSpec.LINE, TrackSegmentSpec.RAMP, TrackSegmentSpec.SINE, TrackSegmentSpec.HILL:
			return segment.get_float(&"length") * scale
		TrackSegmentSpec.ARC:
			return _arc_radius(segment, scale) * absf(deg_to_rad(segment.get_float(&"angle_deg")))
		TrackSegmentSpec.HELIX:
			return _helix_length(segment, scale)
		TrackSegmentSpec.STAIRS:
			return segment.get_float(&"steps") * segment.get_float(&"tread") * scale
	return 0.0


static func _arc_radius(segment: TrackSegmentSpec, scale: float) -> float:
	return maxf(segment.get_float(&"radius"), MIN_RADIUS_DIAMETERS) * scale


static func _helix_radii(segment: TrackSegmentSpec, scale: float) -> Vector2:
	var start_radius := maxf(segment.get_float(&"radius"), MIN_RADIUS_DIAMETERS) * scale
	var end_radius := maxf(segment.get_float(&"radius_end", segment.get_float(&"radius")), MIN_RADIUS_DIAMETERS) * scale
	return Vector2(start_radius, end_radius)


static func _helix_length(segment: TrackSegmentSpec, scale: float) -> float:
	var radii := _helix_radii(segment, scale)
	var total_angle := absf(segment.get_float(&"turns")) * TAU
	if absf(radii.y - radii.x) < 1e-6:
		return total_angle * radii.x
	return total_angle * (radii.y - radii.x) / log(radii.y / radii.x)


## Heading change since the segment start, radians (positive turns right).
static func _yaw_delta(segment: TrackSegmentSpec, scale: float, travelled: float, length_total: float) -> float:
	match segment.kind:
		TrackSegmentSpec.ARC:
			return deg_to_rad(segment.get_float(&"angle_deg")) * travelled / length_total
		TrackSegmentSpec.HELIX:
			var radii := _helix_radii(segment, scale)
			var direction := signf(segment.get_float(&"turns"))
			if absf(radii.y - radii.x) < 1e-6:
				return direction * travelled / radii.x
			var grown := 1.0 + (radii.y - radii.x) * travelled / (length_total * radii.x)
			return direction * length_total / (radii.y - radii.x) * log(grown)
		TrackSegmentSpec.SINE:
			var wavenumber := TAU * segment.get_float(&"periods") / length_total
			var peak_slope := segment.get_float(&"amplitude") * scale * wavenumber
			return atan(peak_slope) * _sine_window(travelled, length_total) * cos(wavenumber * travelled)
	return 0.0


static func _pitch_raw(segment: TrackSegmentSpec, scale: float, travelled: float, length_total: float) -> float:
	var base_slope := tan(-deg_to_rad(segment.get_float(&"descent_deg")))
	if segment.kind == TrackSegmentSpec.HILL:
		var bump := segment.get_float(&"height") * scale * PI / length_total * sin(TAU * travelled / length_total)
		return atan(base_slope + bump)
	return atan(base_slope)


static func _bank_raw(segment: TrackSegmentSpec, travelled: float, length_total: float) -> float:
	var bank := deg_to_rad(segment.get_float(&"bank_deg"))
	match segment.kind:
		TrackSegmentSpec.ARC:
			return signf(segment.get_float(&"angle_deg")) * bank
		TrackSegmentSpec.HELIX:
			return signf(segment.get_float(&"turns")) * bank
		TrackSegmentSpec.SINE:
			return -bank * _sine_window(travelled, length_total) * sin(TAU * segment.get_float(&"periods") * travelled / length_total)
	return 0.0


## Hann window: the weave eases in and out so it leaves and rejoins the straight at the start heading with no net drift.
static func _sine_window(travelled: float, length_total: float) -> float:
	return pow(sin(PI * travelled / length_total), 2.0)


static func _direction(yaw: float, pitch: float) -> Vector3:
	var horizontal := Vector3(sin(yaw), 0.0, -cos(yaw))
	return horizontal * cos(pitch) + Vector3.UP * sin(pitch)


## `entry_value` is what the segment's own function says at travelled = 0; the gap to `from_value` (where the previous
## segment ended) is eased out so the segment keeps its shape instead of being averaged with its neighbour.
static func _blend(from_value: float, entry_value: float, to_value: float, travelled: float, blend_length: float) -> float:
	if blend_length <= 0.0 or travelled >= blend_length:
		return to_value
	return to_value + (from_value - entry_value) * (1.0 - smoothstep(0.0, 1.0, travelled / blend_length))


static func _sinc(value: float) -> float:
	if absf(value) < 1e-9:
		return 1.0
	return sin(value) / value


func _push_sample(position: Vector3, tangent: Vector3, bank: float, drop: float) -> void:
	positions.append(position)
	tangents.append(tangent)
	banks.append(bank)
	drops.append(drop)


func _append_curve(segment: TrackSegmentSpec, scale: float, cursor: Cursor) -> void:
	var length_total := segment_length(segment, scale)
	if length_total <= 1e-6:
		return
	var steps := maxi(ceili(length_total / (STEP_DIAMETERS * scale)), 1)
	var step_length := length_total / steps
	var pitch_blend := minf(length_total * 0.5, PITCH_BLEND_DIAMETERS * scale)
	var bank_blend := minf(length_total * 0.5, BANK_BLEND_DIAMETERS * scale)
	var start_yaw := cursor.yaw
	var entry_pitch := _pitch_raw(segment, scale, 0.0, length_total)
	var entry_bank := _bank_raw(segment, 0.0, length_total)
	var starts_the_path := positions.size() == 1
	var start_pitch := entry_pitch if starts_the_path else cursor.pitch
	var start_bank := entry_bank if starts_the_path else cursor.bank
	if starts_the_path:
		banks[0] = entry_bank
		tangents[0] = _direction(cursor.yaw, entry_pitch)
	for step in steps:
		var near := step * step_length
		var middle := near + step_length * 0.5
		var far := near + step_length
		var yaw_near := _yaw_delta(segment, scale, near, length_total)
		var yaw_far := _yaw_delta(segment, scale, far, length_total)
		var yaw_middle := start_yaw + _yaw_delta(segment, scale, middle, length_total)
		var pitch_middle := _blend(start_pitch, entry_pitch, _pitch_raw(segment, scale, middle, length_total), middle, pitch_blend)
		var chord := step_length * _sinc((yaw_far - yaw_near) * 0.5)
		var heading := Vector3(sin(yaw_middle), 0.0, -cos(yaw_middle))
		cursor.position += (heading + Vector3.UP * tan(pitch_middle)) * chord
		cursor.yaw = start_yaw + yaw_far
		cursor.pitch = _blend(start_pitch, entry_pitch, _pitch_raw(segment, scale, far, length_total), far, pitch_blend)
		cursor.bank = _blend(start_bank, entry_bank, _bank_raw(segment, far, length_total), far, bank_blend)
		_push_sample(cursor.position, _direction(cursor.yaw, cursor.pitch), cursor.bank, 0.0)


## A straight descending run whose surface is a staircase: flat treads and vertical risers. The centerline keeps a
## constant slope; each tread is lifted back up to level by `drop`, and the riser is the ring repeated without it.
func _append_stairs(segment: TrackSegmentSpec, scale: float, cursor: Cursor) -> void:
	var steps := int(segment.get_float(&"steps"))
	var tread := segment.get_float(&"tread") * scale
	var riser := segment.get_float(&"riser") * scale
	if steps <= 0 or tread <= 1e-6:
		return
	var heading := Vector3(sin(cursor.yaw), 0.0, -cos(cursor.yaw))
	var level_tangent := heading
	var start := cursor.position
	for step in range(1, steps + 1):
		var at := start + heading * tread * step + Vector3.DOWN * riser * step
		_push_sample(at, level_tangent, 0.0, riser)
		_push_sample(at, level_tangent, 0.0, 0.0)
	cursor.position = start + heading * tread * steps + Vector3.DOWN * riser * steps
	cursor.pitch = -atan2(riser, tread)
	cursor.bank = 0.0


func _place_bowl(segment: TrackSegmentSpec, scale: float, cursor: Cursor) -> void:
	var radius := segment.get_float(&"radius") * scale
	var depth := segment.get_float(&"depth") * scale
	var lip := segment.get_float(&"lip") * scale
	var heading := Vector3(sin(cursor.yaw), 0.0, -cos(cursor.yaw))
	bowl = {
		"bottom_center": cursor.position + heading * (radius + lip) + Vector3.DOWN * depth,
		"radius": radius,
		"depth": depth,
		"lip": lip,
		"heading": heading,
	}
