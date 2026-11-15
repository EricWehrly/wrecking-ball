extends GutTest
## The sandbox is an empty arena: nobody on the water until a number key spawns a set, each set
## replaces the last, Alt spawns larger fighters, 6 clears the water, and there is no bout to end.

const SCENE := "res://scenes/levels/raft_sandbox.tscn"

var _arena: RaftSandbox


func before_each() -> void:
	RaftSandbox.args_override = PackedStringArray(["--swing-demo"])
	_arena = (load(SCENE) as PackedScene).instantiate() as RaftSandbox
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


func test_it_starts_empty_with_no_bout() -> void:
	assert_eq(_arena.enemies.size(), 0)
	assert_eq(_fighters_in_tree(), 0)
	assert_eq(_arena.find_children("*", "Bout", true, false).size(), 0, "nothing to win or lose")


func test_a_number_key_spawns_its_set_and_the_next_replaces_it() -> void:
	_arena._unhandled_input(_key(KEY_3, false))
	assert_eq(_arena.enemies.map(_id), [&"spearman", &"brute"])
	assert_eq(_fighters_in_tree(), 2)
	_arena._unhandled_input(_key(KEY_1, false))
	assert_eq(_arena.enemies.map(_id), [&"thug"])
	assert_eq(_fighters_in_tree(), 1, "the spearman and brute are gone")


func test_six_clears_the_water() -> void:
	_arena.spawn_set(4, false)
	_arena._unhandled_input(_key(KEY_6, false))
	assert_eq(_arena.enemies.size(), 0)
	assert_eq(_fighters_in_tree(), 0)
	assert_eq(get_tree().get_nodes_in_group(RaftFrame.GROUP).size(), 1, "only her own ball is left")


func test_alt_spawns_larger_fighters_on_larger_balls() -> void:
	var normal := _arena.spawn_set(1, false)[0]
	var normal_radius := normal.home_raft.radius
	var normal_mass := normal.mass()
	_arena._unhandled_input(_key(KEY_2, true))
	var large := _arena.enemies[0]
	assert_almost_eq(large.archetype.size, EnemyArchetype.LARGE_SIZE, 1e-4)
	assert_gt(large.home_raft.radius, normal_radius, "a bigger ball")
	assert_gt(large.mass(), normal_mass, "a heavier man")
	assert_gt(large.body_height(), EnemyArchetypes.shieldman().body_height, "a taller one")


func _id(enemy: RaftEnemy) -> StringName:
	return enemy.archetype.id
