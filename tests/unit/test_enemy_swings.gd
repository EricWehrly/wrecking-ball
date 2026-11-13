extends GutTest
## Aimed swings: the weapon hand goes where the fighter is hitting, not a fixed jab forward.

const BELOW_AHEAD := Vector3(0.0, 0.0, -1.2)
const HEAD_HIGH_AHEAD := Vector3(0.0, 1.7, -1.4)


func test_a_chop_at_a_raft_below_comes_down_low() -> void:
	var low := EnemyPoses.grip(EnemyPoses.Swing.OVERHEAD, EnemyPoses.Phase.STRIKE, 0.0, BELOW_AHEAD)
	var high := EnemyPoses.grip(EnemyPoses.Swing.OVERHEAD, EnemyPoses.Phase.STRIKE, 0.0, HEAD_HIGH_AHEAD)
	assert_lt(low.origin.y, high.origin.y - 0.3, "the hand follows the aim down")
	assert_lt(low.basis.y.y, 0.0, "the blade points down at the raft")


func test_an_overhead_winds_up_above_and_behind() -> void:
	var windup := EnemyPoses.grip(EnemyPoses.Swing.OVERHEAD, EnemyPoses.Phase.WINDUP, 1.0, HEAD_HIGH_AHEAD)
	assert_gt(windup.origin.y, EnemyPoses.SHOULDER.y + 0.3)
	assert_gt(windup.origin.z, -0.1, "drawn back, not out in front")


func test_a_side_swing_sweeps_across_the_aim() -> void:
	var windup := EnemyPoses.grip(EnemyPoses.Swing.SIDE, EnemyPoses.Phase.WINDUP, 1.0, HEAD_HIGH_AHEAD)
	var strike := EnemyPoses.grip(EnemyPoses.Swing.SIDE, EnemyPoses.Phase.STRIKE, 0.0, HEAD_HIGH_AHEAD)
	assert_gt(windup.origin.x, strike.origin.x + 0.4, "from out on the right, across")


func test_a_thrust_drives_along_the_aim_line() -> void:
	var aim := Vector3(0.6, 1.2, -1.5)
	var strike := EnemyPoses.grip(EnemyPoses.Swing.THRUST, EnemyPoses.Phase.STRIKE, 0.0, aim)
	var along := (aim - EnemyPoses.SHOULDER).normalized()
	assert_gt(strike.basis.y.dot(along), 0.99, "the point leads straight at the aim")


func test_each_weapon_uses_the_swings_that_suit_it() -> void:
	assert_eq(EnemyPoses.swings_for(EnemyArchetype.Weapon.SPEAR), [EnemyPoses.Swing.THRUST] as Array[EnemyPoses.Swing])
	assert_gt(EnemyPoses.swings_for(EnemyArchetype.Weapon.SWORD_AND_SHIELD).size(), 2, "a sword chops, sweeps and thrusts")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var seen := {}
	for pick in 30:
		seen[EnemyPoses.pick_swing(EnemyArchetype.Weapon.HAND_AXES, rng)] = true
	assert_eq(seen.size(), 2, "axes vary between chops and sweeps")
