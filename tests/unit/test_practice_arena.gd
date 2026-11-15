extends GutTest
## The practice arena: empty until a number key calls a set, each set replaces the last, Alt calls
## larger fighters, and a finished bout doesn't restart the scene.

const SCENE := "res://scenes/levels/practice.tscn"

var _arena: PracticeArena


func before_each() -> void:
	RaftSandbox.args_override = PackedStringArray(["--swing-demo"])
	_arena = (load(SCENE) as PackedScene).instantiate() as PracticeArena
	add_child_autofree(_arena)
	RaftSandbox.args_override = PackedStringArray()


func _key(keycode: Key, alt: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	event.alt_pressed = alt
	return event


func _fighters_in_tree() -> int:
	return get_tree().get_nodes_in_group(RaftEnemy.GROUP).size()


func test_it_starts_empty() -> void:
	assert_eq(_arena.enemies.size(), 0)
	assert_eq(_fighters_in_tree(), 0)


func test_a_number_key_spawns_its_set_and_the_next_replaces_it() -> void:
	_arena._unhandled_input(_key(KEY_3, false))
	assert_eq(_arena.enemies.map(_id), [&"spearman", &"brute"])
	assert_eq(_fighters_in_tree(), 2)
	_arena._unhandled_input(_key(KEY_1, false))
	assert_eq(_arena.enemies.map(_id), [&"thug"])
	assert_eq(_fighters_in_tree(), 1, "the spearman and brute are gone")
	assert_eq(_arena.bout.enemies, _arena.enemies, "the bout counts the new set")


func test_alt_calls_larger_fighters_on_larger_balls() -> void:
	var normal := _arena.spawn_set(1, false)[0]
	var normal_radius := normal.home_raft.radius
	var normal_mass := normal.mass()
	_arena._unhandled_input(_key(KEY_2, true))
	var large := _arena.enemies[0]
	assert_almost_eq(large.archetype.size, EnemyArchetype.LARGE_SIZE, 1e-4)
	assert_gt(large.home_raft.radius, normal_radius, "a bigger ball")
	assert_gt(large.mass(), normal_mass, "a heavier man")
	assert_gt(large.body_height(), EnemyArchetypes.shieldman().body_height, "a taller one")


func test_a_finished_bout_does_not_restart_the_scene() -> void:
	_arena.spawn_set(0, false)
	EventBus.emit(BoutEnded.new(true))
	await wait_physics_frames(2)
	assert_true(is_instance_valid(_arena) and _arena.is_inside_tree(), "still the same arena")


func _id(enemy: RaftEnemy) -> StringName:
	return enemy.archetype.id
