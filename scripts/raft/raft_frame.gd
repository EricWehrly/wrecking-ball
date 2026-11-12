class_name RaftFrame
extends Node3D
## The raft's radial frame. Nothing near the raft uses engine gravity: "up" at a point is the
## direction away from the raft centre and "height" is the distance from the centre minus the
## radius, so a walker at height 0 stands on the shell wherever it is on the sphere.
##
## Every raft in the tree is in `GROUP`; an airborne walker is pulled toward whichever raft
## attracts it most (`attraction`: mass over distance squared, mass as radius cubed times density).

const GROUP := &"rafts"

@export var radius := 6.0
## Mass per cubic metre of radius; cheaper enemy rafts are lighter.
@export var density := 1.0


func _enter_tree() -> void:
	add_to_group(GROUP)


func center() -> Vector3:
	return global_position


func mass() -> float:
	return density * radius * radius * radius


## Pull strength at `point`; flat inside the shell so standing on it doesn't blow up.
func attraction(point: Vector3) -> float:
	var distance_squared := maxf((point - center()).length_squared(), radius * radius)
	return mass() / distance_squared


func up_at(point: Vector3) -> Vector3:
	var offset := point - center()
	if offset.length_squared() < 1e-8:
		return Vector3.UP
	return offset.normalized()


func height_at(point: Vector3) -> float:
	return (point - center()).length() - radius


func surface_point(point: Vector3, height: float = 0.0) -> Vector3:
	return center() + up_at(point) * (radius + height)


## `vector` with its component along `up` removed, normalised; zero when `vector` is along `up`.
static func tangent(vector: Vector3, up: Vector3) -> Vector3:
	var flat := vector - up * vector.dot(up)
	if flat.length_squared() < 1e-8:
		return Vector3.ZERO
	return flat.normalized()


## A basis whose +Y is `up` and whose -Z is `forward` flattened onto the tangent plane.
static func upright_basis(up: Vector3, forward: Vector3) -> Basis:
	var flat_forward := tangent(forward, up)
	if flat_forward == Vector3.ZERO:
		flat_forward = tangent(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.99 else Vector3.RIGHT, up)
	var z_axis := -flat_forward
	var x_axis := up.cross(z_axis).normalized()
	return Basis(x_axis, up, z_axis)


## The raft in `node`'s tree that pulls hardest at `point` (null when there is none).
static func strongest_at(node: Node, point: Vector3) -> RaftFrame:
	var best: RaftFrame = null
	var best_pull := 0.0
	for candidate in node.get_tree().get_nodes_in_group(GROUP):
		var raft := candidate as RaftFrame
		if raft == null:
			continue
		var pull := raft.attraction(point)
		if pull > best_pull:
			best = raft
			best_pull = pull
	return best
