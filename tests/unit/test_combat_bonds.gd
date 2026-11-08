extends GutTest
## Incoming damage: impact direction to sockets, bond weakening, break-away.

var _arena: CombatFixtures.Arena
var _broke_away: Array[GunBrokeAway] = []
var _detached: Array[GunDetached] = []
var _struck: Array[BallStruck] = []


func before_each() -> void:
	_broke_away.clear()
	_detached.clear()
	_struck.clear()
	_arena = CombatFixtures.arena(self)
	EventBus.subscribe(GunBrokeAway, _on_broke_away)
	EventBus.subscribe(GunDetached, _on_detached)
	EventBus.subscribe(BallStruck, _on_struck)


func after_each() -> void:
	EventBus.unsubscribe(GunBrokeAway, _on_broke_away)
	EventBus.unsubscribe(GunDetached, _on_detached)
	EventBus.unsubscribe(BallStruck, _on_struck)


func _on_broke_away(event: GunBrokeAway) -> void:
	_broke_away.append(event)


func _on_detached(event: GunDetached) -> void:
	_detached.append(event)


func _on_struck(event: BallStruck) -> void:
	_struck.append(event)


func _single_target_hits() -> void:
	_arena.combat.impact_gun_count = 1


func test_a_hit_weakens_the_gun_on_the_side_it_came_from() -> void:
	_single_target_hits()
	var facing_hit := CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	var facing_away := CombatFixtures.gun_facing(_arena, Vector3.LEFT)
	var before := _arena.combat.bond_total()
	_arena.combat.strike(Vector3.RIGHT * 5.0, 5.0)
	assert_lt(_arena.combat.bonds.strength_of(facing_hit), 30.0)
	assert_eq(_arena.combat.bonds.strength_of(facing_away), 30.0)
	assert_lt(_arena.combat.bond_total(), before)


func test_the_hit_follows_the_balls_orientation() -> void:
	_single_target_hits()
	var on_top := CombatFixtures.gun_facing(_arena, Vector3.UP)
	var on_the_side := CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	_arena.ball.rotate_z(-PI / 2.0)
	_arena.combat.strike(Vector3.RIGHT * 5.0, 5.0)
	assert_lt(_arena.combat.bonds.strength_of(on_top), 30.0, "rolled a quarter turn, the old top now faces +X")
	assert_eq(_arena.combat.bonds.strength_of(on_the_side), 30.0)


func test_a_hit_is_shared_among_the_nearest_guns_by_alignment() -> void:
	_arena.combat.impact_gun_count = 3
	var guns: Array[Gun] = []
	for offset in [0.0, 0.25, -0.25, 1.5]:
		guns.append(CombatFixtures.gun_facing(_arena, Vector3(1, offset, 0)))
	_arena.combat.strike(Vector3.RIGHT * 5.0, 6.0)
	var worn := 0
	for gun in guns:
		if _arena.combat.bonds.strength_of(gun) < 30.0:
			worn += 1
	assert_eq(worn, 3, "only the three best-aligned guns share the hit")
	assert_eq(_arena.combat.bonds.strength_of(guns[3]), 30.0)


func test_a_gun_with_few_bonds_is_weakened_more_than_a_well_bonded_one() -> void:
	_single_target_hits()
	var lone := CombatFixtures.gun_facing(_arena, Vector3.LEFT)
	var lattice := GunSocketLattice.for_capacity(GunRig.SOCKET_CAPACITY)
	var centre_socket := lattice.nearest(Vector3.RIGHT, CombatFixtures._is_free.bind(_arena.rig))
	var centre := CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	for neighbour in lattice.neighbours[centre_socket]:
		var gun := Gun.new()
		gun.spec = CombatFixtures.spec(CombatFixtures.PISTOL)
		_arena.world.add_child(gun)
		_arena.rig.attach_now(gun, neighbour, true)
	assert_gt(_arena.rig.bonds_at(centre.socket_index), _arena.rig.bonds_at(lone.socket_index))
	_arena.combat.strike(Vector3.LEFT * 5.0, 3.0)
	_arena.combat.strike(centre.global_position + Vector3.RIGHT * 5.0, 3.0)
	var lone_loss := 30.0 - _arena.combat.bonds.strength_of(lone)
	var centre_loss := 30.0 - _arena.combat.bonds.strength_of(centre)
	assert_gt(lone_loss, centre_loss, "the lone gun is held by the core alone")
	assert_almost_eq(lone_loss, 3.0 * clampf(4.0 / _arena.rig.bonds_at(lone.socket_index), 0.5, 4.0), 0.01)


func test_a_hit_on_a_bare_ball_does_nothing() -> void:
	assert_eq(_arena.combat.strike(Vector3.RIGHT * 5.0, 50.0), 0)
	assert_eq(_broke_away.size(), 0)


func test_a_hit_from_a_side_with_no_guns_still_finds_the_nearest_gun() -> void:
	_single_target_hits()
	var only := CombatFixtures.gun_facing(_arena, Vector3.UP)
	_arena.combat.strike(Vector3.DOWN * 5.0, 5.0)
	assert_lt(_arena.combat.bonds.strength_of(only), 30.0)


func test_total_bond_strength_falls_by_the_weakening_dealt() -> void:
	_single_target_hits()
	var gun := CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	var before := _arena.combat.bond_total()
	_arena.combat.strike(Vector3.RIGHT * 5.0, 2.0)
	assert_almost_eq(before - _arena.combat.bond_total(), 30.0 - _arena.combat.bonds.strength_of(gun), 1e-4)


# --- break-away ---

func _break_the_right_hand_gun() -> Gun:
	_single_target_hits()
	var gun := CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	_arena.combat.strike(Vector3.RIGHT * 5.0, 1000.0)
	return gun


func test_a_gun_whose_bond_reaches_zero_breaks_away() -> void:
	var gun := _break_the_right_hand_gun()
	assert_eq(_arena.rig.attached_count(), 0)
	assert_eq(gun.state, Gun.State.FREE)
	assert_eq(gun.get_parent(), _arena.world, "it is a loose gun in the world again, not a child of the ball")


func test_break_away_is_announced_with_its_socket() -> void:
	var gun := CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	var socket := gun.socket_index
	_single_target_hits()
	_arena.combat.strike(Vector3.RIGHT * 5.0, 1000.0)
	assert_eq(_broke_away.size(), 1)
	assert_eq(_broke_away[0].gun, gun)
	assert_eq(_broke_away[0].socket_index, socket)
	assert_eq(_detached.size(), 1, "the rig's own detach event fires too")


func test_a_broken_gun_is_thrown_outward_and_cannot_be_picked_up_for_a_while() -> void:
	var gun := _break_the_right_hand_gun()
	assert_gt(gun.drift_velocity.dot(Vector3.RIGHT), _arena.combat.breakaway_speed * 0.9)
	assert_almost_eq(gun.cooldown_left, _arena.combat.breakaway_cooldown, 1e-4)
	assert_false(gun.can_be_pulled())


func test_a_broken_gun_becomes_a_pickup_after_the_delay() -> void:
	var gun := _break_the_right_hand_gun()
	gun.cooldown_left = 0.0
	assert_true(gun.can_be_pulled())
	assert_true(gun.is_in_group(Gun.FREE_GROUP))


func test_a_broken_gun_leaves_the_bond_field_and_the_load() -> void:
	var survivor := CombatFixtures.gun_facing(_arena, Vector3.LEFT)
	_single_target_hits()
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	_arena.combat.strike(Vector3.RIGHT * 5.0, 1000.0)
	assert_eq(_arena.combat.bonds.count(), 1)
	assert_eq(_arena.combat.bond_total(), _arena.combat.bonds.strength_of(survivor))
	assert_eq(_arena.rig.attached_count(), 1)


func test_a_gun_that_breaks_stops_firing() -> void:
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	_single_target_hits()
	_arena.combat.strike(Vector3.RIGHT * 5.0, 1000.0)
	var enemy := CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 5.0, CombatFixtures.still_def(1000.0))
	CombatFixtures.run_ticks(_arena, 8)
	assert_eq(enemy.health, 1000.0)


func test_a_regained_gun_has_a_fresh_bond() -> void:
	_single_target_hits()
	var gun := CombatFixtures.gun_facing(_arena, Vector3.RIGHT, CombatFixtures.spec(CombatFixtures.PISTOL))
	_arena.combat.strike(Vector3.RIGHT * 5.0, 20.0)
	assert_lt(_arena.combat.bonds.strength_of(gun), 30.0)
	_arena.rig.detach(gun)
	_arena.rig.attach_now(gun, -1, true)
	assert_eq(_arena.combat.bonds.strength_of(gun), 30.0)


func test_bond_strength_comes_from_the_gun_spec() -> void:
	var sturdy := CombatFixtures.spec(CombatFixtures.CANNON)
	var gun := CombatFixtures.gun_facing(_arena, Vector3.RIGHT, sturdy)
	assert_eq(_arena.combat.bonds.strength_of(gun), sturdy.bond_strength)


func test_clearing_the_rig_clears_the_bond_field() -> void:
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	CombatFixtures.gun_facing(_arena, Vector3.LEFT)
	_arena.rig.clear_guns()
	assert_eq(_arena.combat.bonds.count(), 0)
	assert_eq(_arena.combat.bond_total(), 0.0)


# --- how hits arrive ---

func test_a_ball_struck_event_for_this_ball_weakens_bonds() -> void:
	var gun := CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	EventBus.emit(BallStruck.new(_arena.ball, Vector3.RIGHT * 5.0, 4.0))
	assert_lt(_arena.combat.bonds.strength_of(gun), 30.0)


func test_a_ball_struck_event_for_another_ball_is_ignored() -> void:
	var gun := CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	var other := RigidBody3D.new()
	add_child_autofree(other)
	EventBus.emit(BallStruck.new(other, Vector3.RIGHT * 5.0, 40.0))
	assert_eq(_arena.combat.bonds.strength_of(gun), 30.0)


func test_an_enemy_shot_that_lands_on_the_ball_strikes_it() -> void:
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	EventBus.emit(EnemyProjectileFired.new(
		_arena.ball, Vector3(10, 1, 0), _arena.ball.global_position, 1.0, Vector3(0, -9.8, 0), 6.0,
	))
	assert_eq(_arena.combat.projectiles.count(), 1)
	_arena.combat.advance(0.9)
	assert_eq(_struck.size(), 0, "still in the air")
	_arena.combat.advance(0.2)
	assert_eq(_struck.size(), 1)
	assert_eq(_struck[0].damage, 6.0)
	assert_gt(_struck[0].from_position.x, 5.0, "the hit direction is back toward where it was fired from")


func test_an_enemy_shot_that_lands_elsewhere_misses() -> void:
	var gun := CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	EventBus.emit(EnemyProjectileFired.new(
		_arena.ball, Vector3(10, 1, 0), Vector3(0, 0, 8), 1.0, Vector3(0, -9.8, 0), 6.0,
	))
	_arena.combat.advance(1.1)
	assert_eq(_struck.size(), 0)
	assert_eq(_arena.combat.bonds.strength_of(gun), 30.0)


func test_a_shot_aimed_at_a_ball_that_then_rolls_away_misses() -> void:
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	EventBus.emit(EnemyProjectileFired.new(
		_arena.ball, Vector3(10, 1, 0), _arena.ball.global_position, 1.0, Vector3(0, -9.8, 0), 6.0,
	))
	_arena.ball.global_position = Vector3(0, 0, 6)
	_arena.combat.advance(1.1)
	assert_eq(_struck.size(), 0)
