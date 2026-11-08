class_name GunSocketLattice
extends RefCounted
## Fixed bonding points on a unit sphere (a Fibonacci lattice), their neighbours, and an even fill order.
## Directions only: the rig scales them by the current shell radius.

const NEIGHBOUR_REACH := 1.6

static var _cache: Dictionary = {}

var directions: PackedVector3Array = PackedVector3Array()
var neighbours: Array[PackedInt32Array] = []
## Farthest-point order: any prefix is spread as evenly as the lattice allows.
var fill_order: PackedInt32Array = PackedInt32Array()


static func for_capacity(capacity: int) -> GunSocketLattice:
	if not _cache.has(capacity):
		var lattice := GunSocketLattice.new()
		lattice._build(capacity)
		_cache[capacity] = lattice
	return _cache[capacity]


func size() -> int:
	return directions.size()


func nearest(direction: Vector3, accept: Callable) -> int:
	var best := -1
	var best_dot := -2.0
	for index in directions.size():
		var alignment := directions[index].dot(direction)
		if alignment > best_dot and accept.call(index):
			best = index
			best_dot = alignment
	return best


func _build(capacity: int) -> void:
	var golden_angle := PI * (3.0 - sqrt(5.0))
	for index in capacity:
		var height := 1.0 - 2.0 * (index + 0.5) / capacity
		var ring := sqrt(maxf(1.0 - height * height, 0.0))
		var angle := golden_angle * index
		directions.append(Vector3(cos(angle) * ring, height, sin(angle) * ring))
	_build_neighbours()
	_build_fill_order()


func _build_neighbours() -> void:
	var spacing := sqrt(4.0 * PI / directions.size())
	var threshold := cos(spacing * NEIGHBOUR_REACH)
	for first in directions.size():
		var found := PackedInt32Array()
		for second in directions.size():
			if first != second and directions[first].dot(directions[second]) >= threshold:
				found.append(second)
		neighbours.append(found)


func _build_fill_order() -> void:
	var count := directions.size()
	var nearest_chosen: PackedFloat32Array = PackedFloat32Array()
	nearest_chosen.resize(count)
	nearest_chosen.fill(-2.0)
	var current := 0
	for step in count:
		fill_order.append(current)
		nearest_chosen[current] = 2.0
		var next := -1
		var next_score := 2.0
		for index in count:
			if nearest_chosen[index] > 1.5:
				continue
			nearest_chosen[index] = maxf(nearest_chosen[index], directions[current].dot(directions[index]))
			if nearest_chosen[index] < next_score:
				next_score = nearest_chosen[index]
				next = index
		current = next
