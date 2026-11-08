extends GutTest
## The dev arena: it assembles, the HUD reports, the gun-count keys work, the shipped data loads, and the ball still
## rolls under the normal GUIDE input.

const SCENE := "res://scenes/dev/first_fight.tscn"
const RESOURCE_DIR := "res://resources/combat/"

var _fight: FirstFightDev


func before_each() -> void:
	Gravity.reset()
	_fight = load(SCENE).instantiate()
	add_child_autofree(_fight)
	await get_tree().physics_frame


func after_each() -> void:
	TestInputDriver.release_all()


func _press(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.keycode = keycode
	event.pressed = true
	_fight._unhandled_key_input(event)


func _rig() -> GunRig:
	return _fight.get_node("Ball/GunRig")


func test_the_arena_starts_with_a_ball_starter_guns_and_a_camera() -> void:
	assert_eq(_rig().attached_count(), FirstFightDev.STARTER_GUNS)
	assert_not_null(_fight.get_node("CameraRig/Camera3D"))
	assert_true(_fight.get_node("Ball").is_in_group("ball"))


func test_the_shipped_combat_data_loads() -> void:
	var directory := DirAccess.open(RESOURCE_DIR)
	var loaded := 0
	for file_name in directory.get_files():
		if file_name.ends_with(".tres"):
			assert_not_null(load(RESOURCE_DIR + file_name), file_name)
			loaded += 1
	assert_gte(loaded, 10)


func test_the_shipped_guns_cover_the_cadences_and_both_shot_kinds() -> void:
	var pistol := load(CombatFixtures.PISTOL) as CombatGunSpec
	var rifle := load(CombatFixtures.RIFLE) as CombatGunSpec
	var cannon := load(CombatFixtures.CANNON) as CombatGunSpec
	assert_eq(pistol.cadence, BeatClock.Cadence.QUARTER)
	assert_eq(rifle.cadence, BeatClock.Cadence.EIGHTH)
	assert_eq(cannon.cadence, BeatClock.Cadence.HALF)
	assert_eq(cannon.shot_kind, CombatGunSpec.ShotKind.PROJECTILE)
	assert_eq(pistol.shot_kind, CombatGunSpec.ShotKind.HITSCAN)
	assert_lt(pistol.max_range, rifle.max_range)


func test_the_shipped_waves_and_enemies_are_wired() -> void:
	var spawner := _fight.get_node("Spawner") as WaveSpawner
	assert_eq(spawner.waves.size(), 3)
	for wave in spawner.waves:
		assert_gt(wave.entries.size(), 0)
		for entry in wave.entries:
			assert_not_null(entry.enemy)
			assert_not_null(entry.enemy.drop_rule)
	assert_eq(spawner.anchor, _fight.get_node("Ball"))


func test_plus_and_minus_add_and_remove_a_burst() -> void:
	_press(KEY_EQUAL)
	assert_eq(_rig().attached_count(), FirstFightDev.STARTER_GUNS + FirstFightDev.BURST)
	_press(KEY_MINUS)
	_press(KEY_MINUS)
	assert_eq(_rig().attached_count(), FirstFightDev.STARTER_GUNS - FirstFightDev.BURST)


func test_removing_more_than_exist_stops_at_zero() -> void:
	_press(KEY_MINUS)
	_press(KEY_MINUS)
	_press(KEY_MINUS)
	assert_eq(_rig().attached_count(), 0)


func test_number_keys_jump_to_the_target_counts() -> void:
	_press(KEY_3)
	assert_eq(_rig().attached_count(), 100)
	_press(KEY_4)
	assert_eq(_rig().attached_count(), 200)
	_press(KEY_1)
	assert_eq(_rig().attached_count(), 10)


func test_the_combat_bond_field_follows_the_burst() -> void:
	var combat := _fight.get_node("Ball/CombatController") as CombatController
	_press(KEY_4)
	assert_eq(combat.bonds.count(), 200)
	_press(KEY_1)
	assert_eq(combat.bonds.count(), 10)


func test_the_hud_reports_the_asked_for_numbers() -> void:
	var text := _fight.status_text()
	for expected in ["guns 12", "bond", "wave", "beat", "shots/s"]:
		assert_string_contains(text, expected)


func test_hold_fire_stops_the_controller() -> void:
	var combat := _fight.get_node("Ball/CombatController") as CombatController
	_press(KEY_F)
	assert_false(combat.enabled)
	_press(KEY_F)
	assert_true(combat.enabled)


func test_beat_keys_change_the_tempo() -> void:
	var combat := _fight.get_node("Ball/CombatController") as CombatController
	var before := combat.beat_seconds
	_press(KEY_BRACKETLEFT)
	assert_almost_eq(combat.beat_seconds, before + FirstFightDev.BEAT_STEP, 1e-5)
	assert_almost_eq(combat.clock.beat_seconds, combat.beat_seconds, 1e-5)


func test_the_ball_still_rolls_under_the_normal_input_with_guns_on() -> void:
	var ball := _fight.get_node("Ball") as Ball
	for _frame in 30:
		await get_tree().physics_frame
	var start := ball.global_position
	TestInputDriver.key(KEY_W, true)
	for _frame in 90:
		await get_tree().physics_frame
	TestInputDriver.key(KEY_W, false)
	assert_gt(ball.global_position.distance_to(start), 1.0)


func test_a_running_fight_with_two_hundred_guns_survives_a_few_seconds() -> void:
	_press(KEY_4)
	var spawner := _fight.get_node("Spawner") as WaveSpawner
	spawner.advance(10.0)
	for _frame in 240:
		await get_tree().physics_frame
	assert_gte(spawner.wave_number, 1)
	assert_gt(_rig().attached_count(), 150, "a few seconds in, the ball is still armed")
