@tool
class_name ColosseumLayout
extends RefCounted
## Shared dimensions of the drowned colosseum. Positions on the arena ellipse are parameterised by
## theta (0 = +X, -PI/2 = forward -Z) and `outward`, metres behind the inner wall face (negative = into the arena).

const WATER_Y: float = -3.0
const FLOOR_Y: float = -8.0
const FOUNDATION_Y: float = -8.5
const ARENA_A: float = 45.0
const ARENA_B: float = 41.0
const CLEAR_RADIUS: float = 30.0

const BAY_COUNT: int = 48
const BAY_WIDTH: float = 6.0
const BAY_DEPTH: float = 2.0
const PIER_WIDTH: float = 1.6
const STOREY1_TOP: float = 5.0
const STOREY1_SPRING: float = -1.0
const STOREY2_TOP: float = 13.0
const STOREY2_SPRING: float = 9.2
const ARCH_RADIUS: float = 2.2
const CORNICE_PROJECTION: float = 0.55
const CORRIDOR_BACK: float = 4.5
const PARAPET_TOP: float = 14.2
const PARAPET_DEPTH: float = 0.7

const STAND_FRONT: float = 1.2
const STAND_ROWS: int = 14
const ROW_DEPTH: float = 1.1
const ROW_RISE: float = 0.7
const STAND_BASE_Y: float = STOREY2_TOP
const GALLERY_COLUMN_OUTWARD: float = 17.3
const GALLERY_ROOF_Y: float = 29.0
const ATTIC_INNER: float = 19.5
const ATTIC_OUTER: float = 21.0
const ATTIC_TOP: float = 34.0
const MAST_OUTWARD: float = 21.4
const MAST_TOP: float = 42.0

## Bays between gate_first_bay and gate_last_bay (inclusive) are replaced by the curtain gate.
const GATE_BAY_SPAN: int = 6
const GATE_THETA: float = -PI * 0.5

## Collapsed stretches as Vector2i(first bay, bay count); rings are cut on the same bay edges.
const COLLAPSED_BAYS: Array[Vector2i] = [Vector2i(4, 3), Vector2i(31, 3)]


static func point(theta: float, outward: float, y: float) -> Vector3:
	return Vector3((ARENA_A + outward) * cos(theta), y, (ARENA_B + outward) * sin(theta))


static func inward(theta: float, outward: float = 0.0) -> Vector3:
	return -Vector3(cos(theta) / (ARENA_A + outward), 0.0, sin(theta) / (ARENA_B + outward)).normalized()


static func tangent(theta: float, outward: float = 0.0) -> Vector3:
	return Vector3(-(ARENA_A + outward) * sin(theta), 0.0, (ARENA_B + outward) * cos(theta)).normalized()


static func speed(theta: float, outward: float = 0.0) -> float:
	return Vector2((ARENA_A + outward) * sin(theta), (ARENA_B + outward) * cos(theta)).length()


## Local +X along increasing theta, +Y up, +Z facing the arena centre.
static func wall_basis(theta: float, outward: float = 0.0, x_scale: float = 1.0) -> Basis:
	return Basis(tangent(theta, outward) * x_scale, Vector3.UP, inward(theta, outward))


static func bay_step() -> float:
	return TAU / float(BAY_COUNT)


static func bay_theta(index: int) -> float:
	return GATE_THETA + (float(index) + 0.5) * bay_step()


## Bays are indexed from the gate's right-hand edge, so the gate replaces the last GATE_BAY_SPAN.
static func is_gate_bay(index: int) -> bool:
	var half: int = GATE_BAY_SPAN / 2
	return index < half or index >= BAY_COUNT - half


static func gate_half_width() -> float:
	return ARENA_A * sin(float(GATE_BAY_SPAN / 2) * bay_step())


static func gate_front_z() -> float:
	return -ARENA_B * cos(float(GATE_BAY_SPAN / 2) * bay_step())


static func collapses() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for bays: Vector2i in COLLAPSED_BAYS:
		var first_edge: float = GATE_THETA + float(bays.x) * bay_step()
		var half: float = float(bays.y) * bay_step() * 0.5
		result.append(Vector2(first_edge + half, half))
	return result


static func is_collapsed_bay(index: int) -> bool:
	for bays: Vector2i in COLLAPSED_BAYS:
		if index >= bays.x and index < bays.x + bays.y:
			return true
	return false


static func collapse_weight(theta: float) -> float:
	var weight: float = 0.0
	for collapse: Vector2 in collapses():
		var distance: float = absf(wrapf(theta - collapse.x, -PI, PI))
		weight = maxf(weight, 1.0 - distance / collapse.y)
	return clampf(weight, 0.0, 1.0)


static func is_collapsed(theta: float) -> bool:
	return collapse_weight(theta) > 0.0


## Theta spans outside the gate passage (|x| < gate_half_width on the forward side) at this offset.
static func gate_free_span(outward: float) -> Vector2:
	var half_angle: float = asin(clampf(gate_half_width() / (ARENA_A + outward), -1.0, 1.0))
	return Vector2(GATE_THETA + half_angle, GATE_THETA + TAU - half_angle)


## Continuous theta spans at this offset, minus the gate and (optionally) the collapses.
static func spans(outward: float, cut_collapses: bool) -> Array[Vector2]:
	var free: Vector2 = gate_free_span(outward)
	var result: Array[Vector2] = [free]
	if not cut_collapses:
		return result
	for collapse: Vector2 in collapses():
		var centre: float = collapse.x
		while centre < free.x:
			centre += TAU
		while centre > free.y:
			centre -= TAU
		var next: Array[Vector2] = []
		for span: Vector2 in result:
			var lo: float = centre - collapse.y
			var hi: float = centre + collapse.y
			if hi <= span.x or lo >= span.y:
				next.append(span)
				continue
			if lo > span.x:
				next.append(Vector2(span.x, lo))
			if hi < span.y:
				next.append(Vector2(hi, span.y))
		result = next
	return result


static func horizontal_distance(position: Vector3) -> float:
	return Vector2(position.x, position.z).length()


## 1 at the inner wall face, < 1 inside the arena.
static func ellipse_fraction(position: Vector3) -> float:
	return Vector2(position.x / ARENA_A, position.z / ARENA_B).length()


static func in_gate_approach(position: Vector3) -> bool:
	return position.z < 0.0 and absf(position.x) < gate_half_width() - 3.0
