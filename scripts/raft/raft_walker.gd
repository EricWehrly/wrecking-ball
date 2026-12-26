class_name RaftWalker
extends Node3D
## A kinematic body on a `RaftFrame`'s shell. On the ground: a surface direction plus a height,
## moved along the tangent plane at its feet and re-stood upright on the local radial up every tick.
## In the air (`jump`, or a `push` hard enough to lift it): a free point with a velocity, pulled
## toward whichever raft attracts it most, so a running jump curves off the sphere and a big enough
## leap carries it onto another raft.
## Walk intent is camera-relative (the camera hands over its drive basis through
## `set_camera_basis`, as the `OrbitShotDriver` does for its target), on the ground and in the air.
##
## Nobody has health: a hit is a `push`. On the ground it becomes a slide that friction eats (a
## stagger, which also takes away walking control); a push with enough outward speed lifts off.
##
## `locks_heels` (the hero): landing hooks the heels into the chain, so the landing keeps none of
## the flight's speed and the next step can go any way. Walking off, jumping or taking a push frees them.
##
## A weapon's blow is `take_hit`: a shove plus a wound (`Wounds`: zone from where it landed, tier
## from how hard). Wounds slow walking, spoil balance (bigger shoves), slow recovery and weaken the
## heel lock. `dodge` is a quick low hop along the surface. A `guard` answers strikes (the hero's
## whirl and parry).
##
## Just above the waterline a fighter digs their heels in (`edge_panic`): a creep back uphill, a
## slower walk down and a harder-braked slide. A firm step or a big hit still puts them in.

const WALKERS_GROUP := &"raft_walkers"
## Spin change per second at drive 1 on a raft of `REFERENCE_RAFT_MASS`; lighter rafts turn faster,
## heavier slower, by at most a factor of two either way.
const DRIVE_ACCELERATION := 3.0
const REFERENCE_RAFT_MASS := 5.0
## On its own ball a fighter's footwork, wind-up and aim are this much better.
const HOME_ADVANTAGE := 1.25
## Jogging is matching the ball on purpose: while it jogs, only this share of its unbalanced roll
## still carries it.
const JOGGING_ROLL_SHARE := 0.25
const JOG_MEMORY := 0.2
## The camera leans with the ball by at most this much (radians), and eases there at this rate (1/s).
const CAMERA_MAX_TILT := deg_to_rad(30.0)
const CAMERA_UP_RATE := 6.0
## "Off" a shared ball (walking it, not rolling it, with someone else aboard): the others' roll
## carries you this much further, and blows shove you this much harder.
const OFF_CARRY := 2.0
const OFF_SHOVE := 1.3
## Panic starts this high above the water, as a share of the ball's radius.
const PANIC_BAND := 0.3
## At the waterline: the creep back uphill (m/s), the share of a downhill step lost, and the extra
## braking on a downhill slide (times the usual friction).
const DIG_IN_SPEED := 0.8
const DIG_IN_STEP_RESIST := 0.4
const DIG_IN_BRAKING := 1.0
## The panicked lean back from the water at the waterline (radians), its wobble and how fast (Hz).
const PANIC_TIP := deg_to_rad(14.0)
const PANIC_WOBBLE := deg_to_rad(8.0)
const PANIC_WOBBLE_HZ := 4.0
## Up-speed of a hop onto another ball (m/s), unless it has to climb higher.
const LEAP_HOP_SPEED := 3.0
## Feet this close above another ball, and not rising away from it, land on it (m): fast skims
## otherwise orbit straight past a small ball.
const SKIM_LANDING := 0.5
## It can skim-land back on the ball it left once it's been up this long (s); before that a skim
## would just be the take-off itself.
const SKIM_AFTER_TAKEOFF := 0.3
## The ball being fallen onto pulls the hop along: it aims this share of the way across.
const LEAP_AIM_SHARE := 0.8
## Correcting a hop against its simulated flight: passes, how close (m) is close enough, and how
## long a flight it follows before giving up.
const LEAP_AIM_PASSES := 5
const LEAP_AIM_TOLERANCE := 0.25
const LEAP_PREVIEW_SECONDS := 2.0

@export var walk_speed := 4.0
## Turn rate of the body toward the camera's forward, per second.
@export var face_rate := 10.0
## Speed added along up when jumping (m/s); the walking velocity is kept.
@export var jump_speed := 5.5
## Pull toward the current raft's centre while airborne (m/s^2).
@export var pull_acceleration := 14.0
## Air steering (m/s^2) at full stick, and the tangential speed it can't push past.
@export var air_acceleration := 6.0
@export var air_max_speed := 6.0
## Slide speed lost per second after a push, on the ground.
@export var stagger_friction := 9.0
## Outward speed from a push that lifts the walker off the shell.
@export var lift_off_speed := 2.5
@export var water_level := RaftFrame.WATER_LEVEL
## Upward speed out of the water, back toward the raft the walker came from.
@export var water_bounce_speed := 9.0
## Enemies don't come back out: the water ends their bout.
@export var bounces_from_water := true
@export var locks_heels := false
## Share of the flight's surface speed a landing keeps as a slide when the heels don't lock.
@export var landing_slide_share := 0.25
## Dodge: speed along the surface, the small lift that takes it off the shell, and the rest between dodges.
@export var dodge_speed := 7.5
@export var dodge_lift := 2.2
@export var dodge_cooldown := 0.6
## The hero: raise `HeroWoundsChanged` whenever the wounds change, for the HUD.
@export var reports_wounds := false
## Rolling aptitude. Balance: how much of the ball's roll under it the feet cancel (1 = stands
## still on a spinning ball, 0 = carried round by it). Drive: how hard its jogging spins the ball.
@export var balance := 0.9
@export var drive := 0.9
## How fast jogging at full stick rolls the ball across the water (m/s).
@export var jog_travel_speed := 2.5

## Footwork mode: true = the stick rolls the ball (jogging on the spot), false = walks across it.
var jog_mode := false

var _jogging_left := 0.0
var _stepping := false
var _airborne_time := 0.0

var raft: RaftFrame
## Its own ball (it drives that one a little harder: home advantage).
var home_raft: RaftFrame
var height := 0.0
## Airborne: the free velocity. On the ground: the last tick's surface velocity (walk plus slide).
var velocity := Vector3.ZERO
var airborne := false

var _camera_basis := Basis.IDENTITY
var _camera_up := Vector3.UP
## Where the camera's focus is shifted from the walker (world space; `BodyLean` sets it).
var focus_offset := Vector3.ZERO
var _facing := Vector3.FORWARD
var _slide := Vector3.ZERO
var _takeoff_raft: RaftFrame
var _in_water := false
var _heels_locked := false
var _tangle_factor := 1.0
var _tangle_left := 0.0
var _dodge_cooldown_left := 0.0
var _panic_seconds := 0.0

var wounds := Wounds.new()
var guard: StrikeGuard

var _reported_loads := PackedFloat32Array()


func _enter_tree() -> void:
	add_to_group(WALKERS_GROUP)


func place_on(new_raft: RaftFrame, surface_direction: Vector3, forward: Vector3) -> void:
	raft = new_raft
	airborne = false
	velocity = Vector3.ZERO
	_slide = Vector3.ZERO
	global_position = raft.center() + surface_direction.normalized() * (raft.radius + height)
	_facing = RaftFrame.tangent(forward, up())
	global_basis = RaftFrame.upright_basis(up(), _facing)


func up() -> Vector3:
	if raft == null:
		return Vector3.UP
	return raft.up_at(global_position)


## Forward on the tangent plane (where the body faces).
func facing() -> Vector3:
	return _facing


func right() -> Vector3:
	return _facing.cross(up()).normalized()


func is_in_water() -> bool:
	return _in_water


func heels_locked() -> bool:
	return _heels_locked


## The raft under its feet drifted by `moved` and rolled by `roll` this tick. The drift carries it
## all the way; the roll carries it as far as its balance doesn't cancel. Facing and slide turn
## with whatever part of the roll it went with.
func ride(moved: Vector3, roll: Basis) -> void:
	var from_center := global_position + moved - raft.center()
	var rolled := roll * from_center
	var carried := roll_carry_share()
	var kept := rolled.slerp(from_center, 1.0 - carried)
	global_position = raft.center() + kept
	var turn := Basis.IDENTITY
	if from_center.cross(kept).length_squared() > 1e-12:
		turn = Basis(Quaternion(from_center.normalized(), kept.normalized()))
	_facing = RaftFrame.tangent(turn * _facing, up())
	if _facing == Vector3.ZERO:
		_facing = RaftFrame.tangent(Vector3.FORWARD, up())
	_slide = turn * _slide
	global_basis = RaftFrame.upright_basis(up(), _facing)


## Jogging on the spot to roll its raft along `direction` (horizontal) at up to `speed`; zero speed
## brakes the ball. Nothing while airborne or on something that doesn't roll.
func drive_raft(direction: Vector3, speed: float, delta: float) -> void:
	if raft == null or airborne or not raft.rolls:
		return
	turn_raft(raft.spin_for_travel(direction, speed), delta)


## Jogging to turn its raft toward `target_spin` (rad/s, any axis): rolling it along, or bringing
## a part of it round. As hard as its footwork allows.
func turn_raft(target_spin: Vector3, delta: float) -> void:
	if raft == null or airborne or not raft.rolls:
		return
	_jogging_left = JOG_MEMORY
	var lightness := clampf(REFERENCE_RAFT_MASS / raft.mass(), 0.5, 2.0)
	var home := HOME_ADVANTAGE if raft == home_raft else 1.0
	var rate := DRIVE_ACCELERATION * drive * wounds.walk_factor() * lightness * home
	raft.drive_spin(target_spin, rate, delta)


## How much of the ball's roll under it carries it along (the rest its feet cancel).
func roll_carry_share() -> float:
	var carried := 1.0 - clampf(balance, 0.0, 1.0)
	if _jogging_left > 0.0:
		carried *= JOGGING_ROLL_SHARE
	elif is_off_a_shared_ball():
		carried = minf(carried * OFF_CARRY, 1.0)
	return carried


## Walking (not rolling) a ball someone else is also standing on: easier to carry and shove.
func is_off_a_shared_ball() -> bool:
	if raft == null or airborne or _jogging_left > 0.0:
		return false
	for other in raft.riders():
		if other != self:
			return true
	return false


## Rolling its ball on purpose right now (jogging): steadier on the ball, but not braced to swing.
func is_jogging() -> bool:
	return _jogging_left > 0.0


## Braced for a blow on its raft: standing its ground (not stepping, not jogging, not sliding).
func is_braced() -> bool:
	return not airborne and not _stepping and _jogging_left <= 0.0 and _slide.length() < 0.5


## Whether someone at `from` has a good moment to board this walker's ball (enemies override
## this with their swing state; the hero is always fair game).
func is_open_to_boarding(_from: Vector3) -> bool:
	return true


## Still fighting (an enemy that went in the water is not).
func is_in_bout() -> bool:
	return true


## Relative to the hero's (1); a blow's velocity change is divided by it.
func mass() -> float:
	return 1.0


## Body radius on the shell, for keeping bodies apart (m).
func body_radius() -> float:
	return 0.35


## The raft the current (or last) flight left from.
func takeoff_raft() -> RaftFrame:
	return _takeoff_raft


## 0 while the feet are well clear of the water (or airborne, or on a crate), rising to 1 at the
## waterline. 0 again once under it: digging in saves nobody who is already in.
func edge_panic() -> float:
	if raft == null or airborne or not raft.rolls:
		return 0.0
	var clearance := global_position.y - water_level - WaterWaves.height_at_point(global_position)
	if clearance <= 0.0:
		return 0.0
	return clampf(1.0 - clearance / (raft.radius * PANIC_BAND), 0.0, 1.0)


## The panicked lean for the body model, in the walker's own space: back uphill, wobbling.
func panic_tip() -> Basis:
	var panic := edge_panic()
	if panic <= 0.0:
		return Basis.IDENTITY
	var uphill := global_basis.orthonormalized().inverse() * RaftFrame.tangent(Vector3.UP, up())
	var axis := Vector3.UP.cross(uphill)
	if axis.length_squared() < 1e-8:
		return Basis.IDENTITY
	var wobble := PANIC_WOBBLE * sin(TAU * PANIC_WOBBLE_HZ * _panic_seconds)
	return Basis(axis.normalized(), panic * (PANIC_TIP + wobble))


## 0 when steady, 1 while sliding at walking speed or faster; walking control fades by this much.
func stagger() -> float:
	return clampf(_slide.length() / walk_speed, 0.0, 1.0)


## For the orbit camera: "down" is against the camera up (`update_camera_up`), not the raw radial
## up, which points sideways or down once you're off the top of a small ball.
func gravity_frame() -> GravityFrame:
	return GravityFrame.new(-_camera_up, 0.0)


## Eases the camera up toward the ball's up, tilted no more than `CAMERA_MAX_TILT` from the sky,
## or toward the sky itself while flying or in the water.
func update_camera_up(delta: float) -> void:
	var wanted := Vector3.UP
	if raft != null and not airborne and not _in_water:
		var radial := up()
		var tilt := radial.angle_to(Vector3.UP)
		var axis := Vector3.UP.cross(radial)
		if tilt > 1e-4 and axis.length_squared() > 1e-8:
			wanted = Vector3.UP.rotated(axis.normalized(), minf(tilt, CAMERA_MAX_TILT))
	var eased := _camera_up.lerp(wanted, 1.0 - exp(-CAMERA_UP_RATE * delta))
	_camera_up = eased.normalized() if eased.length_squared() > 1e-8 else wanted


func set_camera_basis(camera_basis: Basis) -> void:
	_camera_basis = camera_basis


## For a walker with no camera (an enemy): drives toward `point` at `throttle` (0..1) this tick,
## by pointing the drive basis at it.
func walk_toward(point: Vector3, throttle: float, delta: float) -> void:
	var up_now := up()
	var toward := RaftFrame.tangent(point - global_position, up_now)
	if toward == Vector3.ZERO:
		walk(Vector3.ZERO, delta)
		return
	set_camera_basis(RaftFrame.upright_basis(up_now, toward))
	walk(Vector3(0.0, 0.0, -clampf(throttle, 0.0, 1.0)), delta)


## For a walker with no camera: steps toward `point` at `throttle` while facing `look_at` (a
## fighter keeps its eyes on its opponent while it shifts its feet).
func step_toward_facing(point: Vector3, look_at: Vector3, throttle: float, delta: float) -> void:
	var up_now := up()
	var look := RaftFrame.tangent(look_at - global_position, up_now)
	if look == Vector3.ZERO:
		look = _facing
	var drive_basis := RaftFrame.upright_basis(up_now, look)
	set_camera_basis(drive_basis)
	var move := RaftFrame.tangent(point - global_position, up_now)
	var intent := Vector3(move.dot(drive_basis.x), 0.0, move.dot(drive_basis.z)) * clampf(throttle, 0.0, 1.0)
	walk(intent, delta)


## Faces `point` without moving (turning at `face_rate`).
func face_toward(point: Vector3, delta: float) -> void:
	var up_now := up()
	var toward := RaftFrame.tangent(point - global_position, up_now)
	if toward != Vector3.ZERO:
		set_camera_basis(RaftFrame.upright_basis(up_now, toward))
	walk(Vector3.ZERO, delta)


## Leaves the shell aimed at `point`: the jump plus `speed` toward it.
func leap_toward(point: Vector3, speed: float) -> bool:
	if raft == null or airborne:
		return false
	var toward := (point - global_position).normalized()
	_take_off(toward * speed + up() * jump_speed)
	return true


## Hops to land on `point`: a low hop (just enough up-speed to clear any climb) and just enough
## speed across to get there in the time it stays up, as if the pull were straight down. A low hop
## keeps it that way: a high one gets swung round by the pull of the ball it's falling onto.
## That first guess is then corrected against the real flight (`_landing_of`): the pull toward a
## big ball's centre carries a hop sideways, and on a ball much bigger than the one it leaves the
## guess sails right over the top.
## `drifting` is the landing ball's drift: the hop leads it to where it will be.
func leap_onto(point: Vector3, drifting: Vector3 = Vector3.ZERO) -> bool:
	if raft == null or airborne:
		return false
	var climb := point.y - global_position.y
	var up_speed := maxf(LEAP_HOP_SPEED, sqrt(maxf(2.0 * pull_acceleration * climb, 0.0)) * 1.15)
	var flight := (up_speed + sqrt(maxf(up_speed * up_speed - 2.0 * pull_acceleration * climb, 0.0))) / pull_acceleration
	var aim := point + Vector3(drifting.x, 0.0, drifting.z) * flight
	var flat := aim - global_position
	flat.y = 0.0
	var across := flat * LEAP_AIM_SHARE / maxf(flight, 0.1)
	var wanted := flat.length()
	if wanted > 1e-3:
		var heading := flat / wanted
		for attempt in LEAP_AIM_PASSES:
			var landed := _landing_of(across + Vector3.UP * up_speed) - global_position
			var reached := landed.dot(heading)
			if reached <= 1e-3 or absf(reached - wanted) < LEAP_AIM_TOLERANCE:
				break
			across *= clampf(wanted / reached, 0.5, 1.5)
	_take_off(across + Vector3.UP * up_speed)
	return true


## Where a flight launched now at `launch` comes down (pulled as `_fly` pulls, rafts held still),
## or where it is after `LEAP_PREVIEW_SECONDS`.
func _landing_of(launch: Vector3) -> Vector3:
	var at := global_position
	var moving := launch
	var step := 1.0 / 60.0
	var elapsed := 0.0
	while elapsed < LEAP_PREVIEW_SECONDS:
		var pulling := RaftFrame.strongest_at(self, at)
		if pulling == null:
			return at
		moving -= pulling.up_at(at) * pull_acceleration * step
		at += moving * step
		elapsed += step
		for candidate in get_tree().get_nodes_in_group(RaftFrame.GROUP):
			var other := candidate as RaftFrame
			if other != null and (other != raft or elapsed > SKIM_AFTER_TAKEOFF) and other.height_at(at) - height <= 0.0:
				return at
	return at


## Slows walking to `factor` of normal for `seconds` (a net).
func tangle(factor: float, seconds: float) -> void:
	_tangle_factor = clampf(factor, 0.0, 1.0)
	_tangle_left = seconds


func is_tangled() -> bool:
	return _tangle_left > 0.0


## Leaves the shell with the walking velocity plus `jump_speed` along up. False when airborne.
func jump() -> bool:
	if raft == null or airborne:
		return false
	_take_off(velocity + up() * jump_speed)
	return true


## A quick low hop along the surface in `direction` (flattened onto the tangent plane; zero means
## straight back). False while airborne or cooling down.
func dodge(direction: Vector3) -> bool:
	if raft == null or airborne or _dodge_cooldown_left > 0.0:
		return false
	var up_now := up()
	var along := RaftFrame.tangent(direction, up_now)
	if along == Vector3.ZERO:
		along = -_facing
	_dodge_cooldown_left = dodge_cooldown
	_take_off(along * dodge_speed * wounds.walk_factor() + up_now * dodge_lift)
	EventBus.emit(FighterDodged.new(self, along))
	return true


## `dodge` toward a camera-relative walk intent (as `walk` takes it).
func dodge_with_intent(intent: Vector3) -> bool:
	return dodge(_drive_direction(intent, up()))


## How this fighter answers a strike from `attacker` (the guard's call; none without one).
func defend_against(attacker: RaftWalker) -> StrikeGuard.Defence:
	return guard.defend(attacker) if guard != null else StrikeGuard.Defence.NONE


## A weapon's blow landing at `hit_point`: wounds the zone it struck (tier from the blow's size
## after mass) and shoves, harder on bad balance. `velocity_change` is already divided by mass.
func take_hit(velocity_change: Vector3, hit_point: Vector3) -> void:
	if raft == null:
		return
	var tier := Wounds.tier_for(velocity_change.length())
	var zone := hit_zone(hit_point)
	wounds.add(zone, tier)
	push(velocity_change * wounds.balance_factor() * (OFF_SHOVE if is_off_a_shared_ball() else 1.0))
	if zone == Wounds.Zone.HEAD:
		tangle(0.3, 0.4 + 0.4 * float(tier))
	EventBus.emit(WoundTaken.new(self, zone, tier, hit_point, reports_wounds))
	_report_wounds()


func _report_wounds() -> void:
	if not reports_wounds:
		return
	var loads := PackedFloat32Array()
	var lasting := PackedFloat32Array()
	for zone in Wounds.Zone.size():
		loads.append(snappedf(wounds.load_of(zone), 0.01))
		lasting.append(snappedf(wounds.lasting(zone), 0.01))
	if loads == _reported_loads:
		return
	_reported_loads = loads
	EventBus.emit(HeroWoundsChanged.new(loads, lasting))


## Which zone a hit at `point` strikes, from its height over the feet and its side.
func hit_zone(point: Vector3) -> Wounds.Zone:
	var offset := point - global_position
	var up_now := up()
	var height_share := clampf(offset.dot(up_now) / body_height(), 0.0, 1.0)
	var side_share := offset.dot(right()) / body_radius()
	return Wounds.zone_for(height_share, side_share)


func body_height() -> float:
	return 1.75


## A change of velocity from a bump or a hit (the caller divides the blow by the walker's mass).
func push(velocity_change: Vector3) -> void:
	if raft == null:
		return
	_heels_locked = false
	if airborne:
		velocity += velocity_change
		return
	var up_now := up()
	var outward := velocity_change.dot(up_now)
	var along_surface := velocity_change - up_now * outward
	if outward >= lift_off_speed:
		_take_off(velocity + velocity_change)
		return
	_slide += along_surface


## `intent`: x right, z toward the camera (forward is -z), length up to 1. One tick of movement.
func walk(intent: Vector3, delta: float) -> void:
	if raft == null or delta <= 0.0:
		return
	_tangle_left = maxf(_tangle_left - delta, 0.0)
	_dodge_cooldown_left = maxf(_dodge_cooldown_left - delta, 0.0)
	_jogging_left = maxf(_jogging_left - delta, 0.0)
	wounds.tick(delta)
	_report_wounds()
	if guard != null:
		guard.tick(delta)
	_stepping = intent.length() > 0.1
	update_camera_up(delta)
	_airborne_time = _airborne_time + delta if airborne else 0.0
	_panic_seconds = _panic_seconds + delta if edge_panic() > 0.0 else 0.0
	if airborne:
		_fly(intent, delta)
	elif jog_mode:
		var along := _drive_direction(intent, up())
		drive_raft(along, jog_travel_speed * minf(intent.length(), 1.0), delta)
		_walk_shell(Vector3.ZERO, delta)
	else:
		_walk_shell(intent, delta)
	_touch_water()


func _take_off(launch_velocity: Vector3) -> void:
	velocity = launch_velocity
	_slide = Vector3.ZERO
	_heels_locked = false
	airborne = true
	_takeoff_raft = raft


func _drive_direction(intent: Vector3, up_now: Vector3) -> Vector3:
	var camera_forward := RaftFrame.tangent(-_camera_basis.z, up_now)
	var camera_right := RaftFrame.tangent(_camera_basis.x, up_now)
	return camera_right * intent.x - camera_forward * intent.z


func _walk_shell(intent: Vector3, delta: float) -> void:
	var up_now := up()
	if _heels_locked and intent != Vector3.ZERO:
		_heels_locked = false
	var control := (1.0 - stagger()) * (_tangle_factor if is_tangled() else 1.0)
	var step := _drive_direction(intent, up_now) * walk_speed * wounds.walk_factor() * control
	var panic := edge_panic()
	var downhill := RaftFrame.tangent(Vector3.DOWN, up_now)
	step -= downhill * maxf(step.dot(downhill), 0.0) * DIG_IN_STEP_RESIST * panic
	var braking := 1.0 + DIG_IN_BRAKING * panic if _slide.dot(downhill) > 0.0 else 1.0
	var surface_velocity := step + _slide - downhill * DIG_IN_SPEED * panic
	var before := global_position
	var next := global_position + surface_velocity * delta
	if not raft.holds(next):
		global_position = next
		_take_off(surface_velocity)
		return
	global_position = raft.surface_point(next, height)
	velocity = (global_position - before) / delta
	var new_up := up()
	_slide = RaftFrame.tangent(_slide, new_up) * move_toward(_slide.length(), 0.0, stagger_friction * wounds.recovery_factor() * braking * delta)
	_turn_toward_camera(delta)


func _fly(intent: Vector3, delta: float) -> void:
	var strongest := RaftFrame.strongest_at(self, global_position)
	if strongest != null:
		raft = strongest
	var up_now := up()
	var steer := _drive_direction(intent, up_now)
	if steer != Vector3.ZERO:
		var tangential := velocity - up_now * velocity.dot(up_now)
		if tangential.dot(steer.normalized()) < air_max_speed:
			velocity += steer * air_acceleration * delta
	velocity -= up_now * pull_acceleration * delta
	global_position += velocity * delta
	_land_if_touching()
	_turn_toward_camera(delta)


func _land_if_touching() -> void:
	for candidate in get_tree().get_nodes_in_group(RaftFrame.GROUP):
		var other := candidate as RaftFrame
		if other == null:
			continue
		var above := other.height_at(global_position) - height
		var rising := velocity.dot(other.up_at(global_position))
		var touching := above <= 0.0 and rising <= 0.0
		var skimming := above <= SKIM_LANDING and rising <= 0.5 and (other != _takeoff_raft or _airborne_time > SKIM_AFTER_TAKEOFF)
		if not touching and not skimming:
			continue
		raft = other
		airborne = false
		var landing_up := raft.up_at(global_position)
		var impact := mass() * maxf(-velocity.dot(landing_up), 0.0)
		raft.take_landing(self, impact, global_position)
		var plants := locks_heels and wounds.heels_hold()
		_heels_locked = plants
		_slide = Vector3.ZERO if plants else (velocity - landing_up * velocity.dot(landing_up)) * landing_slide_share
		velocity = Vector3.ZERO
		global_position = raft.surface_point(global_position, height)
		EventBus.emit(RaftLanded.new(self, raft, raft != _takeoff_raft))
		return


func _touch_water() -> void:
	var was_in_water := _in_water
	_in_water = global_position.y < water_level + WaterWaves.height_at_point(global_position)
	if not _in_water:
		return
	if not was_in_water:
		EventBus.emit(WaterTouched.new(self, global_position))
	if bounces_from_water and airborne and velocity.y < 0.0:
		var home := _takeoff_raft if _takeoff_raft != null else raft
		var toward_home := home.center() - global_position
		toward_home.y = 0.0
		velocity = Vector3.UP * water_bounce_speed + toward_home.limit_length(1.0) * air_max_speed * 0.5


func _turn_toward_camera(delta: float) -> void:
	var new_up := up()
	var camera_forward := RaftFrame.tangent(-_camera_basis.z, new_up)
	_facing = RaftFrame.tangent(_facing, new_up)
	if camera_forward != Vector3.ZERO and _facing != Vector3.ZERO:
		var angle := _facing.signed_angle_to(camera_forward, new_up)
		var step := angle * clampf(face_rate * delta, 0.0, 1.0)
		if absf(angle) > PI * 0.9:
			step = signf(angle if angle != 0.0 else 1.0) * maxf(absf(step), face_rate * delta)
		_facing = _facing.rotated(new_up, step)
	if _facing == Vector3.ZERO:
		_facing = RaftFrame.tangent(Vector3.FORWARD, new_up)
	global_basis = RaftFrame.upright_basis(new_up, _facing)
