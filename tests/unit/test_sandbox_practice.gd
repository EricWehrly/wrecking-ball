extends GutTest
## Practice in the sandbox: `--practice` starts it empty, a number key calls a set in place of the
## last, Alt calls larger fighters, and once a set is called a finished bout doesn't restart it.

const SCENE := "res://scenes/levels/raft_sandbox.tscn"

var _arena: RaftSandbox


func before_each() -> void:
	_arena = _sandbox(["--swing-demo", "--practice"])


func _sandbox(args: Array[String]) -> RaftSandbox:
	RaftSandbox.args_override = PackedStringArray(args)
	var sandbox := (load(SCENE) as PackedScene).instantiate() as RaftSandbox
	add_child_autofree(sandbox)
	RaftSandbox.args_override = PackedStringArray()
	return sandbox


func _key(keycode: Key, alt: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	event.alt_pressed = alt
	return event


func _fighters_in_tree() -> int:
	return get_tree().get_nodes_in_group(RaftEnemy.GROUP).size()


func test_practice_starts_empty() -> void:
	assert_eq(_arena.enemies.size(), 0)
	assert_eq(_fighters_in_tree(), 0)
	assert_true(_arena.practising)


func test_a_number_key_spawns_its_set_and_the_next_replaces_it() -> void:
	_arena._unhandled_input(_key(KEY_3, false))
	assert_eq(_arena.enemies.map(_id), [&"spearman", &"brute"])
	assert_eq(_fighters_in_tree(), 2)
	_arena._unhandled_input(_key(KEY_1, false))
	assert_eq(_arena.enemies.map(_id), [&"thug"])
	assert_eq(_fighters_in_tree(), 1, "the spearman and brute are gone")
	assert_eq(_arena.bout.enemies, _arena.enemies, "the bout counts the new set")


func test_alt_calls_larger_fighters_on_larger_balls() -> void:
	var normal := _arena.call_practice_set(1, false)[0]
	var normal_radius := normal.home_raft.radius
	var normal_mass := normal.mass()
	_arena._unhandled_input(_key(KEY_2, true))
	var large := _arena.enemies[0]
	assert_almost_eq(large.archetype.size, EnemyArchetype.LARGE_SIZE, 1e-4)
	assert_gt(large.home_raft.radius, normal_radius, "a bigger ball")
	assert_gt(large.mass(), normal_mass, "a heavier man")
	assert_gt(large.body_height(), EnemyArchetypes.shieldman().body_height, "a taller one")


func test_calling_a_set_in_a_normal_bout_replaces_it_and_stops_the_restart() -> void:
	var sandbox := _sandbox(["--swing-demo", "--enemies=thug,netter"])
	assert_false(sandbox.practising)
	sandbox.call_practice_set(1, false)
	assert_true(sandbox.practising, "a finished bout won't restart the scene now")
	assert_eq(sandbox.enemies.map(_id), [&"shieldman"])


func _id(enemy: RaftEnemy) -> StringName:
	return enemy.archetype.id
