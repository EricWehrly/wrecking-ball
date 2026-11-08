class_name SocketCone
extends RefCounted
## Finds the sockets around a direction without scanning the whole lattice. The Fibonacci lattice's index runs
## monotonically from the top pole to the bottom pole, so every cone is a contiguous band of indices.

const BAND_MARGIN := 1


## Inclusive index range (x to y) that contains every socket within `half_angle` of `local_direction`.
static func index_band(lattice: GunSocketLattice, local_direction: Vector3, half_angle: float) -> Vector2i:
	var count := lattice.size()
	var elevation := asin(clampf(local_direction.y, -1.0, 1.0))
	var upper := sin(minf(elevation + half_angle, PI * 0.5))
	var lower := sin(maxf(elevation - half_angle, -PI * 0.5))
	var first := int(floor((1.0 - upper) * count * 0.5 - 0.5)) - BAND_MARGIN
	var last := int(ceil((1.0 - lower) * count * 0.5 - 0.5)) + BAND_MARGIN
	return Vector2i(maxi(first, 0), mini(last, count - 1))
