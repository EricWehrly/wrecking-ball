class_name RaftFrame
extends Node3D
## The raft's radial frame. Nothing near the raft uses engine gravity: "up" at a point is the
## direction away from the raft centre and "height" is the distance from the centre minus the
## radius, so a walker at height 0 stands on the shell wherever it is on the sphere.
##
## Every raft in the tree is in `GROUP`; an airborne walker is pulled toward whichever raft
## attracts it most (`attraction`: mass over distance squared, mass as radius cubed times density).
##
## Rafts float `SUBMERGED_SHARE` under the water (`float_at` sets the height) and drift on it: a
## velocity on the water plane that drag eats, carrying their grounded riders. Two rafts that touch
## bump: they separate by mass, swap momentum along the contact, and the bump shoves their riders.

const GROUP := &"rafts"
const WATER_LEVEL := -3.0
## Share of the ball under the water (a touch over half, so the waterline is just above the equator).
const SUBMERGED_SHARE := 0.51
## Raft mass in hero masses per cubic metre of radius at density 1.
const MASS_SCALE := 0.15
const BUMP_RESTITUTION := 0.3
## Share of a bump's closing speed that shoves each rider.
const BUMP_RIDER_SHOVE := 0.8
## Rafts resting against each other don't shove their riders: only a knock this fast or faster does.
const BUMP_SHOVE_FROM := 0.8

@export var radius := 6.0
## Mass per cubic metre of radius; cheaper enemy rafts are lighter.
@export var density := 1.0
## Drift speed lost per second on the water (exponential).
@export var water_drag := 0.9
@export var max_drift_speed := 6.0
## 1 = rolls as if it were rolling on the water without slipping; 0 = slides without turning.
@export var roll_share := 1.0

## Horizontal drift on the water.
var velocity := Vector3.ZERO


func _enter_tree() -> void:
	add_to_group(GROUP)


func center() -> Vector3:
	return global_position


## In hero masses: what a shove on the raft is divided by.
func mass() -> float:
	return density * radius * radius * radius * MASS_SCALE


static func float_height(raft_radius: float) -> float:
	return WATER_LEVEL - (2.0 * SUBMERGED_SHARE - 1.0) * raft_radius


## Places the raft on the water over `point` (only x and z are used).
func float_at(point: Vector3) -> void:
	global_position = Vector3(point.x, float_height(radius), point.z)


## A change of drift velocity (only the horizontal part counts).
func push(velocity_change: Vector3) -> void:
	velocity += Vector3(velocity_change.x, 0.0, velocity_change.z)
	velocity = velocity.limit_length(max_drift_speed)


## Accelerates the drift toward `direction` (horizontal), for a raft its rider steers.
func paddle(direction: Vector3, acceleration: float, top_speed: float, delta: float) -> void:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.length_squared() < 1e-6:
		return
	var along := velocity.dot(flat.normalized())
	if along < top_speed:
		velocity += flat.normalized() * acceleration * delta


func _physics_process(delta: float) -> void:
	drift(delta)


## One tick on the water (public so tests can step it): move, drag, carry riders, bump.
func drift(delta: float) -> void:
	var before := global_position
	velocity *= exp(-water_drag * delta)
	global_position = Vector3(before.x, float_height(radius), before.z) + velocity * delta
	var moved := global_position - before
	if moved.length_squared() > 0.0:
		var roll := _roll(moved)
		_carry_riders(moved, roll)
	_bump_neighbours()


## Turns the ball as it drifts, as if rolling on the water: about the horizontal axis across the
## drift, by distance over radius times `roll_share`.
func _roll(moved: Vector3) -> Basis:
	var flat := Vector3(moved.x, 0.0, moved.z)
	if flat.length_squared() < 1e-10 or roll_share <= 0.0:
		return Basis.IDENTITY
	var axis := Vector3.UP.cross(flat).normalized()
	var roll := Basis(axis, flat.length() / radius * roll_share)
	global_basis = (roll * global_basis).orthonormalized()
	return roll


## Grounded riders go with the raft: carried by its drift and turned with its roll, so a rolling
## raft walks its riders around unless they walk against it.
func _carry_riders(moved: Vector3, roll: Basis) -> void:
	for node in get_tree().get_nodes_in_group(RaftWalker.WALKERS_GROUP):
		var walker := node as RaftWalker
		if walker == null or walker.raft != self or walker.airborne:
			continue
		var from_center := walker.global_position + moved - center()
		walker.global_position = center() + roll * from_center
		walker.turn_with_raft(roll)


func _bump_neighbours() -> void:
	for node in get_tree().get_nodes_in_group(GROUP):
		var other := node as RaftFrame
		if other == null or other == self or other.get_instance_id() < get_instance_id():
			continue
		var offset := other.center() - center()
		offset.y = 0.0
		var distance := offset.length()
		var overlap := radius + other.radius - distance
		if overlap <= 0.0 or distance < 1e-4:
			continue
		var normal := offset / distance
		var total := mass() + other.mass()
		global_position -= normal * overlap * other.mass() / total
		other.global_position += normal * overlap * mass() / total
		var closing := (velocity - other.velocity).dot(normal)
		if closing <= 0.0:
			continue
		var impulse := (1.0 + BUMP_RESTITUTION) * closing / (1.0 / mass() + 1.0 / other.mass())
		velocity -= normal * impulse / mass()
		other.velocity += normal * impulse / other.mass()
		if closing >= BUMP_SHOVE_FROM:
			_shove_riders(-normal, closing * other.mass() / total)
			other._shove_riders(normal, closing * mass() / total)
		EventBus.emit(RaftBumped.new(self, other, closing))


func _shove_riders(direction: Vector3, speed: float) -> void:
	for node in get_tree().get_nodes_in_group(RaftWalker.WALKERS_GROUP):
		var walker := node as RaftWalker
		if walker != null and walker.raft == self and not walker.airborne:
			walker.push(direction * speed * BUMP_RIDER_SHOVE)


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
