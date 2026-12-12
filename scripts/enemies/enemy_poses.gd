class_name EnemyPoses
extends RefCounted
## Where the weapon hand goes, aimed at what the fighter is hitting. Poses are built in the
## fighter's local frame (-Z forward, +Y up, +X right) from the direction from its right shoulder
## to the aim point, so a chop comes down on a raft below as readily as on a head, and a side
## swing sweeps across whatever it's aimed at. A pose is a grip transform whose +Y is the blade.
##
## Swings: OVERHEAD (raised behind the head, brought down onto the aim), SIDE (drawn out to the
## right, swept across the aim), THRUST (drawn back, driven along the aim line). Each weapon picks
## among the swings that suit it, so blows vary.

enum Phase { GUARD, WINDUP, STRIKE, RECOVER }
enum Swing { OVERHEAD, SIDE, THRUST }

const SHOULDER := Vector3(0.22, 1.45, 0.0)
const ARM := 0.72


static func swings_for(weapon: EnemyArchetype.Weapon) -> Array[Swing]:
	match weapon:
		EnemyArchetype.Weapon.SPEAR, EnemyArchetype.Weapon.NET_AND_TRIDENT:
			return [Swing.THRUST]
		EnemyArchetype.Weapon.SWORD_AND_SHIELD:
			return [Swing.SIDE, Swing.OVERHEAD, Swing.THRUST]
		EnemyArchetype.Weapon.SCISSOR:
			return [Swing.SIDE, Swing.THRUST]
		EnemyArchetype.Weapon.LASSO, EnemyArchetype.Weapon.BASH_SHIELD, EnemyArchetype.Weapon.JAVELINS, EnemyArchetype.Weapon.POLE_HOOK, EnemyArchetype.Weapon.CAESTUS:
			return [Swing.THRUST]
	return [Swing.OVERHEAD, Swing.SIDE]


## Jogging (rolling its ball) leaves no footing for a big swing: a jab or a quick sweep only.
static func jogging_swing(weapon: EnemyArchetype.Weapon) -> Swing:
	var options := swings_for(weapon)
	return Swing.THRUST if options.has(Swing.THRUST) else Swing.SIDE


static func pick_swing(weapon: EnemyArchetype.Weapon, rng: RandomNumberGenerator) -> Swing:
	var options := swings_for(weapon)
	return options[rng.randi_range(0, options.size() - 1)]


## The grip for `swing` at `phase` (`amount` 0..1 through a wind-up or recovery), aimed at
## `aim_local` (the aim point in the fighter's local frame).
static func grip(swing: Swing, phase: Phase, amount: float, aim_local: Vector3) -> Transform3D:
	var aim := (aim_local - SHOULDER).normalized()
	if not aim.is_finite() or aim == Vector3.ZERO:
		aim = Vector3.FORWARD
	var side := aim.cross(Vector3.UP)
	side = side.normalized() if side.length_squared() > 1e-4 else Vector3.RIGHT
	var guard := _pose(SHOULDER + Vector3(0.05, -0.35, -0.3), aim + Vector3.UP * 1.2, side)
	var windup: Transform3D
	var strike: Transform3D
	match swing:
		Swing.OVERHEAD:
			windup = _pose(SHOULDER + Vector3.UP * 0.5 - aim * 0.15, Vector3.UP * 0.4 - aim, side)
			strike = _pose(SHOULDER + aim * ARM * 0.95, aim - Vector3.UP * 0.3, side)
		Swing.SIDE:
			windup = _pose(SHOULDER + side * 0.45 + Vector3.UP * 0.1, side - aim * 0.3, Vector3.UP)
			strike = _pose(SHOULDER + aim * ARM * 0.9 - side * 0.35, aim - side * 0.6, Vector3.UP)
		_:
			windup = _pose(SHOULDER - aim * 0.3 + Vector3.DOWN * 0.1, aim, side)
			strike = _pose(SHOULDER + aim * ARM, aim, side)
	match phase:
		Phase.WINDUP:
			return guard.interpolate_with(windup, amount)
		Phase.STRIKE:
			return strike
		Phase.RECOVER:
			return strike.interpolate_with(guard, amount)
	return guard


## A grip at `position` with its blade (+Y) along `blade` and its flat facing across `across`.
static func _pose(position: Vector3, blade: Vector3, across: Vector3) -> Transform3D:
	var y := blade.normalized()
	var x := (across - y * across.dot(y))
	x = x.normalized() if x.length_squared() > 1e-6 else y.cross(Vector3.FORWARD).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), position)


## Where the left hand goes, given the right-hand grip: on the haft for two-handed weapons, the
## shield held forward, the off-hand axe mirrored at guard, the net held low.
static func off_hand(weapon: EnemyArchetype.Weapon, grip_transform: Transform3D) -> Transform3D:
	match weapon:
		EnemyArchetype.Weapon.SPEAR:
			return Transform3D(grip_transform.basis, grip_transform.origin + grip_transform.basis.y * 0.7)
		EnemyArchetype.Weapon.GREAT_AXE:
			return Transform3D(grip_transform.basis, grip_transform.origin + grip_transform.basis.y * 0.4)
		EnemyArchetype.Weapon.SWORD_AND_SHIELD:
			return Transform3D(Basis.IDENTITY, Vector3(-0.28, 1.15, -0.42))
		EnemyArchetype.Weapon.HAND_AXES:
			return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-35.0)), Vector3(-0.32, 1.05, -0.3))
		EnemyArchetype.Weapon.NET_AND_TRIDENT:
			return Transform3D(Basis.IDENTITY, Vector3(-0.3, 0.95, -0.2))
		EnemyArchetype.Weapon.SCISSOR:
			return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-80.0)), Vector3(-0.26, 1.2, -0.45))
		EnemyArchetype.Weapon.POLE_HOOK:
			return Transform3D(grip_transform.basis, grip_transform.origin + grip_transform.basis.y * 0.6)
		EnemyArchetype.Weapon.CAESTUS:
			return Transform3D(Basis.IDENTITY, Vector3(-0.22, 1.3, -0.35))
		EnemyArchetype.Weapon.LASSO:
			return Transform3D(Basis.IDENTITY, Vector3(-0.3, 1.0, -0.15))
	return Transform3D(Basis.IDENTITY, Vector3(-0.32, 0.9, -0.06))
