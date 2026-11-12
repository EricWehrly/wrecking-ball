class_name EnemyPoses
extends RefCounted
## Grip poses per weapon, in the fighter's local frame (-Z forward, +Y up, +X right). A pose is
## the right-hand grip position and the blade's pitch about X (0 = blade up, -90 = pointing ahead,
## positive = tipped back over the shoulder).

enum Phase { GUARD, WINDUP, STRIKE, RECOVER }


class Pose:
	var position: Vector3
	var pitch_degrees: float

	func _init(p_position: Vector3, p_pitch_degrees: float) -> void:
		position = p_position
		pitch_degrees = p_pitch_degrees

	func lerp_to(other: Pose, weight: float) -> Pose:
		return Pose.new(position.lerp(other.position, weight), lerpf(pitch_degrees, other.pitch_degrees, weight))


## `[guard, windup, strike]`.
static func for_weapon(weapon: EnemyArchetype.Weapon) -> Array[Pose]:
	match weapon:
		EnemyArchetype.Weapon.SPEAR, EnemyArchetype.Weapon.NET_AND_TRIDENT:
			return [Pose.new(Vector3(0.25, 1.15, -0.1), -80.0), Pose.new(Vector3(0.28, 1.2, 0.3), -85.0), Pose.new(Vector3(0.12, 1.3, -0.95), -90.0)]
		EnemyArchetype.Weapon.GREAT_AXE:
			return [Pose.new(Vector3(0.25, 1.0, -0.25), -20.0), Pose.new(Vector3(0.3, 1.9, 0.2), 35.0), Pose.new(Vector3(0.05, 0.75, -0.8), -125.0)]
	return [Pose.new(Vector3(0.32, 1.05, -0.3), -35.0), Pose.new(Vector3(0.38, 1.6, 0.05), 40.0), Pose.new(Vector3(0.12, 1.05, -0.75), -100.0)]


static func blend(poses: Array[Pose], phase: Phase, amount: float) -> Pose:
	match phase:
		Phase.WINDUP:
			return poses[0].lerp_to(poses[1], amount)
		Phase.STRIKE:
			return poses[2]
		Phase.RECOVER:
			return poses[2].lerp_to(poses[0], amount)
	return poses[0]


## Where the left hand goes, given the right-hand grip: on the haft for two-handed weapons, the
## shield held forward, the off-hand axe mirrored at guard, the net held low.
static func off_hand(weapon: EnemyArchetype.Weapon, grip: Transform3D) -> Transform3D:
	match weapon:
		EnemyArchetype.Weapon.SPEAR:
			return Transform3D(grip.basis, grip.origin + grip.basis.y * 0.7)
		EnemyArchetype.Weapon.GREAT_AXE:
			return Transform3D(grip.basis, grip.origin + grip.basis.y * 0.4)
		EnemyArchetype.Weapon.SWORD_AND_SHIELD:
			return Transform3D(Basis.IDENTITY, Vector3(-0.28, 1.15, -0.42))
		EnemyArchetype.Weapon.HAND_AXES:
			return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-35.0)), Vector3(-0.32, 1.05, -0.3))
		EnemyArchetype.Weapon.NET_AND_TRIDENT:
			return Transform3D(Basis.IDENTITY, Vector3(-0.3, 0.95, -0.2))
	return Transform3D(Basis.IDENTITY, Vector3(-0.32, 0.9, -0.06))
