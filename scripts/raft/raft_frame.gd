class_name RaftFrame
extends Node3D
## The raft's radial frame. Nothing near the raft uses engine gravity: "up" at a point is the
## direction away from the raft centre and "height" is the distance from the centre minus the
## radius, so a walker at height 0 stands on the shell wherever it is on the sphere.
##
## Every raft in the tree is in `GROUP`; an airborne walker is pulled toward whichever raft
## attracts it most (`attraction`: mass over distance squared, mass as radius cubed times density).
##
## Rafts float `SUBMERGED_SHARE` under the water (`float_at` sets the height) and move on it two
## ways. **Spin** (`spin`, rad/s) is what feet put in (`drive_spin`): the water resists it and grips
## it, so a spinning ball creeps the way its top is moving. **Drift** (`velocity`) is the motion on
## the water plane: the creep plus any shove, eaten by drag. Riders are carried by both
## (`RaftWalker.ride`), as far as their balance lets them be. Two rafts that touch bump: they
## separate by mass, swap momentum along the contact, and a hard knock shoves their riders.

const GROUP := &"rafts"
const WATER_LEVEL := -3.0
## Share of the ball under the water (a touch over half, so the waterline is just above the equator).
const SUBMERGED_SHARE := 0.51
## Raft mass in hero masses per cubic metre of radius at density 1 (a rider-sized ball of about
## 0.8 m radius weighs about two and a half heroes).
const MASS_SCALE := 5.0
const BUMP_RESTITUTION := 0.3
## Share of a bump's closing speed that shoves each rider.
const BUMP_RIDER_SHOVE := 0.8
## Rafts resting against each other don't shove their riders: only a knock this fast or faster does.
const BUMP_SHOVE_FROM := 0.8
## A spinning ball creeps at this share of its top's speed, and drift catches up with that at
## `GRIP_RATE` per second.
const WATER_GRIP := 0.8
const GRIP_RATE := 5.0
## A shove sets the ball rolling a little: this share of the spin that would roll it at that speed.
const PUSH_SPIN_SHARE := 0.5
## A rider's weight off the top tips the ball toward him: spin gained per second (rad/s^2) per hero
## mass, at the ball's side (scaled by how far off the top, and by how light the ball is).
const TIP_RATE := 0.4
## Standing within this much of the top (horizontal offset over radius) tips nothing: only a rider
## out on the shoulder drags the ball over.
const TIP_DEAD_ZONE := 0.4
## On its own ball a rider counter-steps against its own weight: it tips only this share.
const HOME_TIP_SHARE := 0.25
## Blows on the raft (`take_blow`): radius chipped off per unit of impulse, the shove a rider gets
## per unit (capped), and the share of it a braced rider still feels.
const CHIP_PER_IMPULSE := 0.0015
const SHAKE_PER_IMPULSE := 0.06
const MAX_SHAKE := 4.0
const BRACED_SHAKE_SHARE := 0.25
## Buoyancy: a landing sinks the ball (impact over mass, in m/s of downward bob), and it springs
## back with this stiffness and damping (per second squared, per second).
const SINK_PER_IMPACT := 2.0
const BUOYANCY := 40.0
const BOB_DAMPING := 6.0
## Share of a landing's impact that jolts the others standing on the ball (as a shake).
const LANDING_JOLT := 1.5
## Buoyancy grows fast the deeper a ball goes: it never sinks more than this share of its radius.
const MAX_SINK_SHARE := 0.2
## Waves: drift gained per unit of water slope per second (rafts slide down a wave's face), and the
## rise speed (m/s) past which a wave's lift jolts the riders, with the jolt per m/s of rise.
const WAVE_PUSH := 6.0
const WAVE_JOLT_FROM := 0.6
const WAVE_JOLT := 30.0
## Drift a passing front carries a raft along with, per metre of its height, per second.
const WAVE_CARRY := 2.5
## A hooked blow rolls the raft toward the attacker: spin (rad/s) per unit of impulse over raft mass.
const HOOK_SPIN_PER_IMPULSE := 1.0

@export var radius := 6.0
## Mass per cubic metre of radius; cheaper enemy rafts are lighter.
@export var density := 1.0
## Drift speed lost per second on the water (exponential).
@export var water_drag := 0.9
@export var max_drift_speed := 6.0
## Spin lost to the water per second (exponential).
@export var spin_drag := 0.6
## False for things that don't roll (crates): no spin, riders only carried by drift.
@export var rolls := true
## Chipping never takes it below this radius (m).
@export var min_radius := 0.35

## True when wound-chain links (`RaftLinks`) own its size: blows snap strands there instead of
## chipping the radius directly, and the links' own shrink is what shows.
var links_manage_size := false

## Horizontal drift on the water.
var velocity := Vector3.ZERO
## How far it's pushed down from where it floats (m, negative = sunk), and how fast that's changing.
var bob := 0.0
var bob_velocity := 0.0
## The wave height under it last tick (m), and seconds before a wave can jolt its riders again.
var wave_lift := 0.0
var _wave_jolt_cooldown := 0.0
## Angular velocity, rad/s.
var spin := Vector3.ZERO
## Its spiked section, if it has one (`ArmedSection` sets this).
var armed: ArmedSection
## This tick's footwork from every rider, blended by strength (`drive_spin`); cleared each `drift`.
var _spin_before_drives := Vector3.ZERO
var _drive_target_sum := Vector3.ZERO
var _drive_rate_sum := 0.0
var _driven := false


var _built_radius := 0.0


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	_built_radius = radius


## A weapon or the wrecking ball came down on it at `point` with `impulse` (speed times mass):
## chips the ball smaller, and shakes its riders (`shake`). Along `drag`, a hooked blow drags it
## toward the attacker and rolls it that way too, so its top (and whoever can't keep their balance
## on it) turns toward him.
## `lander` came down on it with `impact` (its mass times its speed into the surface): the ball
## sinks, then buoyancy springs it back up, and everyone else on it is jolted. A heavier lander
## sinks it further; a heavier rider rides the jolt out better (`shake` divides by rider mass).
func take_landing(lander: RaftWalker, impact: float, point: Vector3) -> void:
	if impact <= 0.0:
		return
	bob_velocity -= impact * SINK_PER_IMPACT / mass()
	shake(impact * LANDING_JOLT, point, lander)


func take_blow(impulse: float, point: Vector3, drag: Vector3 = Vector3.ZERO) -> void:
	chip(impulse * CHIP_PER_IMPULSE)
	var flat := Vector3(drag.x, 0.0, drag.z)
	if flat.length_squared() > 1e-8:
		push(flat.normalized() * impulse * 0.3 / mass())
		if rolls:
			spin += Vector3.UP.cross(flat.normalized()) * impulse * HOOK_SPIN_PER_IMPULSE / mass()
	shake(impulse, point)


func chip(amount: float) -> void:
	if links_manage_size:
		return
	radius = maxf(radius - amount, min_radius)
	_apply_visual_scale()


## Everyone standing on it is thrown off balance, away from where the blow landed, unless braced.
func shake(impulse: float, point: Vector3, spared: RaftWalker = null) -> void:
	var strength := minf(impulse * SHAKE_PER_IMPULSE, MAX_SHAKE)
	for node in get_tree().get_nodes_in_group(RaftWalker.WALKERS_GROUP):
		var walker := node as RaftWalker
		if walker == null or walker == spared or walker.raft != self or walker.airborne:
			continue
		var away := tangent(walker.global_position - point, walker.up())
		if away == Vector3.ZERO:
			away = walker.facing()
		var share := BRACED_SHAKE_SHARE if walker.is_braced() else 1.0
		walker.push(away * strength * share / walker.mass())
	EventBus.emit(RaftShaken.new(self, point, impulse))


func _apply_visual_scale() -> void:
	if _built_radius <= 0.0 or links_manage_size:
		return
	var turned := global_basis.orthonormalized()
	global_basis = turned.scaled_local(Vector3.ONE * (radius / _built_radius))

func center() -> Vector3:
	return global_position


## In hero masses: what a shove on the raft is divided by.
func mass() -> float:
	return density * radius * radius * radius * MASS_SCALE


## The vertical part of the radial up at the waterline: a rider standing below this is in the water.
static func waterline_up() -> float:
	return 2.0 * SUBMERGED_SHARE - 1.0


static func float_height(raft_radius: float) -> float:
	return WATER_LEVEL - (2.0 * SUBMERGED_SHARE - 1.0) * raft_radius


## The height its centre floats at (a crate floats differently).
func rest_height() -> float:
	return float_height(radius)


## Places the raft on the water over `point` (only x and z are used).
func float_at(point: Vector3) -> void:
	global_position = Vector3(point.x, rest_height(), point.z)


## Whether `point` is over something to stand on (a sphere always is; a crate only over its top).
func holds(_point: Vector3) -> bool:
	return true


## A change of drift velocity (only the horizontal part counts); it also sets the ball rolling a little.
func push(velocity_change: Vector3) -> void:
	var flat := Vector3(velocity_change.x, 0.0, velocity_change.z)
	velocity = (velocity + flat).limit_length(max_drift_speed)
	if rolls:
		var kick := Vector3.UP.cross(flat) / radius * PUSH_SPIN_SHARE
		spin += kick
		_spin_before_drives += kick


## How fast the top of the ball moves (relative to its centre).
func top_velocity() -> Vector3:
	return spin.cross(Vector3.UP * radius)


## The surface's velocity at `point` (relative to the centre): what carries a rider standing there.
func surface_velocity_at(point: Vector3) -> Vector3:
	return spin.cross(point - center())


## The spin that, once the water grips it, creeps the ball along `direction` at `speed`.
func spin_for_travel(direction: Vector3, speed: float) -> Vector3:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.length_squared() < 1e-8 or speed <= 0.0:
		return Vector3.ZERO
	return Vector3.UP.cross(flat.normalized()) * speed / (radius * WATER_GRIP)


## Feet turning the ball: moves the spin toward `target` by at most `rate` rad/s^2. Several riders
## in one tick pull together: the spin heads for their strength-weighted target at their combined
## rate, so equal drives opposite ways cancel and the stronger wins (in any order).
func drive_spin(target: Vector3, rate: float, delta: float) -> void:
	if not rolls or rate <= 0.0:
		return
	if not _driven:
		_driven = true
		_spin_before_drives = spin
		_drive_target_sum = Vector3.ZERO
		_drive_rate_sum = 0.0
	_drive_target_sum += target * rate
	_drive_rate_sum += rate
	spin = _spin_before_drives.move_toward(_drive_target_sum / _drive_rate_sum, _drive_rate_sum * delta)


func _physics_process(delta: float) -> void:
	drift(delta)


## One tick on the water (public so tests can step it): spin drag and grip, drift, roll, carry
## riders, bump.
func drift(delta: float) -> void:
	_driven = false
	if rolls:
		_tip_under_riders(delta)
		spin *= exp(-spin_drag * delta)
		_grip_water(delta)
	var before := global_position
	velocity *= exp(-water_drag * delta)
	bob_velocity += (-BUOYANCY * bob - BOB_DAMPING * bob_velocity) * delta
	bob += bob_velocity * delta
	_ride_waves(before, delta)
	if bob < -MAX_SINK_SHARE * radius:
		bob = -MAX_SINK_SHARE * radius
		bob_velocity = maxf(bob_velocity, 0.0)
	global_position = Vector3(before.x, rest_height() + bob + wave_lift, before.z) + velocity * delta
	var moved := global_position - before
	var roll := Basis.IDENTITY
	if rolls and spin.length_squared() > 1e-10:
		roll = Basis(spin.normalized(), spin.length() * delta)
		global_basis = (roll * global_basis).orthonormalized()
		_apply_visual_scale()
	if moved.length_squared() > 0.0 or roll != Basis.IDENTITY:
		_carry_riders(moved, roll)
	_bump_neighbours()


## Floats on the waves: lifted by the height under it, pushed down the water's slope, and a fast
## rise (a wave front arriving) jolts its riders.
func _ride_waves(at: Vector3, delta: float) -> void:
	var lift := WaterWaves.height_at_point(at)
	var rise := (lift - wave_lift) / delta
	wave_lift = lift
	var slope := WaterWaves.slope_at_point(at)
	var carry := WaterWaves.carry_at_point(at)
	velocity += (Vector3(-slope.x, 0.0, -slope.y) * WAVE_PUSH + Vector3(carry.x, 0.0, carry.y) * WAVE_CARRY) * delta
	_wave_jolt_cooldown = maxf(_wave_jolt_cooldown - delta, 0.0)
	if rise > WAVE_JOLT_FROM and _wave_jolt_cooldown <= 0.0:
		_wave_jolt_cooldown = 1.0
		shake(rise * WAVE_JOLT, center() - Vector3(slope.x, 0.0, slope.y).normalized() * radius)


## The water pulls the drift toward the spin's creep (it only adds speed along the creep).
func _grip_water(delta: float) -> void:
	var creep := top_velocity() * WATER_GRIP
	creep.y = 0.0
	var creep_speed := creep.length()
	if creep_speed < 1e-4:
		return
	var direction := creep / creep_speed
	var short_by := creep_speed - velocity.dot(direction)
	if short_by > 0.0:
		velocity += direction * minf(short_by * GRIP_RATE * delta, short_by)


## Riders' weight off the top rolls the ball toward them, heavier riders more, light balls more.
func _tip_under_riders(delta: float) -> void:
	var lightness := clampf(RaftWalker.REFERENCE_RAFT_MASS / mass(), 0.5, 2.0)
	for walker in riders():
		var offset := walker.global_position - center()
		offset.y = 0.0
		var off_top := (minf(offset.length() / radius, 1.0) - TIP_DEAD_ZONE) / (1.0 - TIP_DEAD_ZONE)
		if off_top <= 0.0:
			continue
		var axis := Vector3.UP.cross(offset.normalized())
		var home := HOME_TIP_SHARE if walker.home_raft == self else 1.0
		spin += axis * TIP_RATE * walker.mass() * off_top * lightness * home * delta


## Walkers standing on this ball now (not airborne).
func riders() -> Array[RaftWalker]:
	var found: Array[RaftWalker] = []
	for node in get_tree().get_nodes_in_group(RaftWalker.WALKERS_GROUP):
		var walker := node as RaftWalker
		if walker != null and walker.raft == self and not walker.airborne:
			found.append(walker)
	return found


## Grounded riders go with the raft: carried by its drift and by its roll, as far as their
## balance lets the roll take them (`RaftWalker.ride`).
func _carry_riders(moved: Vector3, roll: Basis) -> void:
	for walker in riders():
		walker.ride(moved, roll)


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
