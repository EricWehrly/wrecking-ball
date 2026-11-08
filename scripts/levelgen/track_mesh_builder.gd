class_name TrackMeshBuilder
extends RefCounted
## Turns paths and profiles into TrackMeshData: a swept cross-section, a revolved bowl, rail ties.

const BOWL_SEGMENTS := 48
const BOWL_FILLET_STEPS := 10


## Sweeps closed `rings` (see TrackProfile) along `path`, capping both ends.
static func sweep(path: TrackPath, rings: Array[PackedVector2Array]) -> TrackMeshData:
	var data := TrackMeshData.new()
	var count := path.sample_count()
	if count < 2:
		return data
	var frames: Array[Basis] = []
	for i in count:
		frames.append(path.frame_at(i))
	for ring in rings:
		_sweep_ring(data, path, frames, ring)
	return data


static func _sweep_ring(data: TrackMeshData, path: TrackPath, frames: Array[Basis], ring: PackedVector2Array) -> void:
	var ring_size := ring.size()
	var previous := _ring_points(path, frames, ring, 0)
	for i in range(1, path.sample_count()):
		var current := _ring_points(path, frames, ring, i)
		var frame := frames[i - 1]
		for j in ring_size:
			var next_j := (j + 1) % ring_size
			var edge := ring[next_j] - ring[j]
			var outward := frame.x * edge.y - frame.y * edge.x
			data.add_quad(previous[j], previous[next_j], current[next_j], current[j], outward)
		previous = current
	_add_cap(data, _ring_points(path, frames, ring, 0), ring, -path.tangents[0])
	var last := path.sample_count() - 1
	_add_cap(data, _ring_points(path, frames, ring, last), ring, path.tangents[last])


static func _ring_points(path: TrackPath, frames: Array[Basis], ring: PackedVector2Array, sample: int) -> PackedVector3Array:
	var points := PackedVector3Array()
	var base := path.positions[sample] + Vector3.UP * path.drops[sample]
	var frame := frames[sample]
	for point in ring:
		points.append(base + frame.x * point.x + frame.y * point.y)
	return points


static func _add_cap(data: TrackMeshData, points: PackedVector3Array, ring: PackedVector2Array, outward: Vector3) -> void:
	var triangles := Geometry2D.triangulate_polygon(ring)
	for i in range(0, triangles.size(), 3):
		data.add_triangle(points[triangles[i]], points[triangles[i + 1]], points[triangles[i + 2]], outward)


## Revolves a closed (radius, height) ring about the vertical axis through `center`.
static func revolve(ring: PackedVector2Array, center: Vector3, segments: int = BOWL_SEGMENTS) -> TrackMeshData:
	var data := TrackMeshData.new()
	var ring_size := ring.size()
	for segment in segments:
		var near := TAU * segment / segments
		var far := TAU * (segment + 1) / segments
		var radial_near := Vector3(sin(near), 0.0, -cos(near))
		var radial_far := Vector3(sin(far), 0.0, -cos(far))
		var radial_middle := (radial_near + radial_far).normalized()
		for j in ring_size:
			var next_j := (j + 1) % ring_size
			var edge := ring[next_j] - ring[j]
			var outward := radial_middle * edge.y + Vector3.UP * -edge.x
			data.add_quad(
				center + radial_near * ring[j].x + Vector3.UP * ring[j].y,
				center + radial_near * ring[next_j].x + Vector3.UP * ring[next_j].y,
				center + radial_far * ring[next_j].x + Vector3.UP * ring[next_j].y,
				center + radial_far * ring[j].x + Vector3.UP * ring[j].y,
				outward)
	return data


## Skate bowl: flat floor, quarter-circle transition up to the rim, then a flat lip a track can end flush against.
static func bowl_ring(radius: float, depth: float, lip: float, thickness: float) -> PackedVector2Array:
	var transition := minf(depth, radius * 0.6)
	var flat_radius := radius - transition
	var top := PackedVector2Array([Vector2(0.0, 0.0)])
	for i in range(BOWL_FILLET_STEPS + 1):
		var angle := (PI * 0.5) * i / BOWL_FILLET_STEPS
		top.append(Vector2(flat_radius + transition * sin(angle), transition - transition * cos(angle)))
	if depth > transition + 1e-5:
		top.append(Vector2(radius, depth))
	top.append(Vector2(radius + lip, depth))
	return TrackProfile.solid_from_top(top, thickness)


static func bowl(bowl_info: Dictionary, thickness: float) -> TrackMeshData:
	var ring := bowl_ring(float(bowl_info["radius"]), float(bowl_info["depth"]), float(bowl_info["lip"]), thickness)
	return revolve(ring, bowl_info["bottom_center"] as Vector3)


## Cross-bars under a rail pair, one every `spacing` of travelled distance.
static func rail_ties(path: TrackPath, spacing: float, half_length: float, half_thickness: float, drop_below_axis: float) -> TrackMeshData:
	var data := TrackMeshData.new()
	var travelled := 0.0
	var next_tie := spacing * 0.5
	for i in range(1, path.sample_count()):
		travelled += path.positions[i].distance_to(path.positions[i - 1])
		if travelled < next_tie:
			continue
		next_tie += spacing
		var frame := path.frame_at(i)
		var center := path.positions[i] + frame.y * -drop_below_axis
		_add_box(data, center, frame, Vector3(half_length, half_thickness, half_thickness * 2.0))
	return data


static func _add_box(data: TrackMeshData, center: Vector3, frame: Basis, half: Vector3) -> void:
	var axes := [frame.x, frame.y, frame.z]
	for axis_index in 3:
		var normal_axis: Vector3 = axes[axis_index]
		var u_axis: Vector3 = axes[(axis_index + 1) % 3]
		var v_axis: Vector3 = axes[(axis_index + 2) % 3]
		var half_n: float = half[axis_index]
		var half_u: float = half[(axis_index + 1) % 3]
		var half_v: float = half[(axis_index + 2) % 3]
		for side: float in [-1.0, 1.0]:
			var face := center + normal_axis * half_n * side
			data.add_quad(
				face - u_axis * half_u - v_axis * half_v,
				face + u_axis * half_u - v_axis * half_v,
				face + u_axis * half_u + v_axis * half_v,
				face - u_axis * half_u + v_axis * half_v,
				normal_axis * side)
