extends GutTest
## The run's opening: nothing but the hero, her ball and the water; the mace comes with the first
## gateway; then one enemy at a time before the crowds. Also the room list and the arena's walls.

const SCENE := "res://scenes/levels/arena_run.tscn"
const RADIUS := 1.9

var _scene: ArenaRun


func after_each() -> void:
	RaftSandbox.args_override = PackedStringArray()


func _run(extra_args: PackedStringArray = PackedStringArray()) -> ArenaRun:
	var args := PackedStringArray(["--intro-seconds=0"])
	args.append_array(extra_args)
	RaftSandbox.args_override = args
	_scene = (load(SCENE) as PackedScene).instantiate() as ArenaRun
	add_child_autofree(_scene)
	return _scene


func _frames(count: int) -> void:
	for _frame in count:
		await get_tree().physics_frame


## Puts the hero's raft, and her on it, `depth` metres past the gate's facade.
func _put_through_gate(depth: float) -> void:
	var target_z := ColosseumLayout.gate_front_z() - depth
	var shift := Vector3(0.0, 0.0, target_z - _scene.raft.center().z)
	_scene.raft.global_position += shift
	_scene.walker.global_position += shift


func _enemy_nodes() -> Array[Node]:
	return get_tree().get_nodes_in_group(RaftEnemy.GROUP)


func test_the_first_room_is_the_hero_her_ball_and_the_water() -> void:
	_run()
	await _frames(3)
	assert_eq(_enemy_nodes().size(), 0, "nobody else on the water")
	assert_eq(get_tree().get_nodes_in_group(RaftFrame.GROUP).size(), 1, "one ball")
	assert_false(_scene.rig.equipped, "no mace yet")
	assert_true(_scene.walker.jog_mode, "WASD rolls the ball")
	assert_eq(_scene.director.room_index, 0)


func test_the_intro_starts_the_camera_looking_down_and_tilts_it_up() -> void:
	RaftSandbox.args_override = PackedStringArray(["--intro-seconds=0.5"])
	_scene = (load(SCENE) as PackedScene).instantiate() as ArenaRun
	add_child_autofree(_scene)
	var orbit := _scene.camera_rig.orbit
	assert_almost_eq(orbit.pitch, RoomDirector.INTRO_PITCH, 0.001, "starts looking down at the water")
	assert_eq(_scene.director.phase, RoomDirector.Phase.INTRO)
	assert_false(_scene.director.gate_is_open(), "the gateway waits for the tilt")
	await _frames(int((RoomDirector.INTRO_DELAY + 0.5) * 60.0) + 30)
	assert_almost_eq(orbit.pitch, _scene.director.resting_pitch, 0.01, "settled at the normal angle")
	assert_eq(_scene.director.phase, RoomDirector.Phase.CLEARED, "and then the way on opens")


func test_the_colosseum_builds_after_the_water() -> void:
	_run()
	var colosseum := _scene.arena as DrownedColosseum
	assert_not_null(colosseum.find_child("Water", true, false), "the water is there at once")
	assert_false(colosseum.is_built(), "the walls follow")
	await _frames(10)
	assert_true(colosseum.is_built())


func test_the_mace_comes_with_the_gateway_and_one_enemy_follows() -> void:
	_run()
	await _frames(240)
	var director := _scene.director
	assert_true(director.gate_is_open(), "the curtains are back")
	_put_through_gate(2.0)
	await _frames(5)
	assert_true(_scene.rig.equipped, "she took the mace up passing the curtains")
	assert_eq(director.room_index, 0, "still on the way through")
	_put_through_gate(RoomDirector.TRANSITION_DEPTH + 1.0)
	await _frames(150)
	assert_eq(director.room_index, 1)
	assert_eq(_enemy_nodes().size(), 1, "one enemy")
	assert_eq((_enemy_nodes()[0] as RaftEnemy).archetype.id, &"thug")
	assert_eq(director.phase, RoomDirector.Phase.FIGHTING)
	assert_true(director.gate.is_closed(), "and the gate is shut behind the fight")
	assert_true(_scene.rig.equipped, "she keeps the mace")


func test_beating_the_enemy_opens_the_gate() -> void:
	_run(PackedStringArray(["--room=1"]))
	await _frames(3)
	assert_true(_scene.rig.equipped)
	var enemy := _enemy_nodes()[0] as RaftEnemy
	EventBus.emit(WaterTouched.new(enemy, enemy.global_position))
	await _frames(30)
	assert_eq(_scene.director.phase, RoomDirector.Phase.CLEARED)
	assert_gt(_scene.director.gate.open_amount, 0.0, "the curtains are drawing back")


func test_falling_in_retries_the_same_room() -> void:
	_run(PackedStringArray(["--room=2"]))
	await _frames(3)
	var before_id := _enemy_nodes()[0].get_instance_id()
	EventBus.emit(WaterTouched.new(_scene.walker, _scene.walker.global_position))
	await _frames(int((RoomDirector.RETRY_SECONDS + RoomDirector.FADE_SECONDS * 2.0) * 60.0) + 40)
	assert_eq(_scene.director.room_index, 2, "same room")
	assert_eq(_scene.director.phase, RoomDirector.Phase.FIGHTING)
	assert_eq(_enemy_nodes().size(), 1)
	assert_ne(_enemy_nodes()[0].get_instance_id(), before_id, "a fresh enemy")
	assert_eq((_enemy_nodes()[0] as RaftEnemy).archetype.id, &"shieldman")


func test_an_unarmed_hero_swings_nothing() -> void:
	_run()
	await _frames(3)
	_scene.rig.press_swing()
	await _frames(60)
	assert_eq(_scene.rig.sim.mode, SwingSim.Mode.FLAIL, "no mace, no spin")


func test_the_hero_stays_in_the_arena_and_out_of_a_shut_gate() -> void:
	_run(PackedStringArray(["--room=1"]))
	await _frames(3)
	_put_through_gate(6.0)
	await _frames(3)
	var wall_z := ColosseumLayout.gate_front_z() + _scene.raft.radius
	assert_gt(_scene.raft.center().z, wall_z - 0.05, "the shut curtains stop the ball")
	assert_gt(_scene.walker.global_position.z, wall_z - 2.5, "and she goes with it")


func test_the_first_rooms_teach_one_enemy_at_a_time() -> void:
	assert_true(RoomSequence.room(0).is_empty(), "the arrival is empty")
	var seen: Array[StringName] = []
	for index in range(1, 5):
		var spec := RoomSequence.room(index)
		assert_eq(spec.enemy_ids.size(), 1, "room %d has one enemy" % index)
		assert_false(seen.has(spec.enemy_ids[0]), "room %d is a new kind" % index)
		seen.append(spec.enemy_ids[0])
	for index in range(5, RoomSequence.authored_count()):
		assert_gt(RoomSequence.room(index).enemy_ids.size(), 1, "room %d is a crowd" % index)


func test_every_room_names_real_enemies_and_stays_a_sane_size() -> void:
	var unknown := 0
	var oversized := 0
	for index in 60:
		var spec := RoomSequence.room(index)
		oversized += 1 if spec.enemy_ids.size() > RoomSequence.MAX_ENEMIES else 0
		for id in spec.enemy_ids:
			unknown += 1 if EnemyArchetypes.by_id(id) == null else 0
	assert_eq(unknown, 0, "every id is an archetype")
	assert_eq(oversized, 0, "no more than the cap")


func test_generated_rooms_introduce_each_new_kind_alone_and_repeat_per_index() -> void:
	var first := RoomSequence.authored_count()
	var met := RoomSequence.met_kinds(0)
	var introduced: Array[StringName] = []
	for step in RoomSequence.INTRODUCTIONS.size() * 2:
		var spec := RoomSequence.room(first + step)
		var fresh: Array[StringName] = []
		for id in spec.enemy_ids:
			if not met.has(id):
				fresh.append(id)
		if not fresh.is_empty():
			assert_eq(spec.enemy_ids.size(), 1, "a new kind comes alone")
			introduced.append(fresh[0])
			met.append(fresh[0])
		assert_eq(RoomSequence.room(first + step).enemy_ids, spec.enemy_ids, "a retry gets the same room")
	assert_eq(introduced, RoomSequence.INTRODUCTIONS, "every kind got its turn, in order")


func test_the_arena_wall_leaves_the_middle_alone_and_pulls_back_a_ball_outside_it() -> void:
	var inside := Vector3(3.0, -3.0, 5.0)
	assert_eq(ArenaBounds.contained(inside, RADIUS, false), inside)
	var outside := ArenaBounds.contained(Vector3(80.0, -3.0, 10.0), RADIUS, false)
	assert_lt(outside.x, ColosseumLayout.ARENA_A, "pulled in from the wall")
	assert_eq(outside.y, -3.0, "height untouched")


func test_a_shut_gate_is_a_wall_and_an_open_one_a_way_through() -> void:
	var facade := ColosseumLayout.gate_front_z()
	var passage := Vector3(0.0, -3.0, facade - 6.0)
	assert_gt(ArenaBounds.contained(passage, RADIUS, false).z, facade, "shut: held in front of the curtains")
	assert_eq(ArenaBounds.contained(passage, RADIUS, true), passage, "open: free to ride the passage")
	var beside := Vector3(CurtainGate.CLEAR_HALF_WIDTH_OPEN + 2.0, -3.0, facade + 1.0)
	assert_gt(ArenaBounds.contained(beside, RADIUS, true).z, facade + RADIUS, "beside the opening is still wall")
	var wide := Vector3(9.0, -3.0, facade - 6.0)
	assert_almost_eq(absf(ArenaBounds.contained(wide, RADIUS, true).x), CurtainGate.CLEAR_HALF_WIDTH_OPEN - RADIUS, 0.001, "the passage walls hold it in")
