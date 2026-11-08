extends GutTest
## Enemy bodies are capsules that read apart by colour and height, stand on the ground and leave the hit volume alone.

var _arena: CombatFixtures.Arena


func before_each() -> void:
	_arena = CombatFixtures.arena(self)


func _enemy_from(def_path: String) -> Enemy:
	var enemy := CombatFixtures.enemy_at(_arena, Vector3(8.0, 0.0, 0.0), load(def_path))
	return enemy


func _body_of(enemy: Enemy) -> MeshInstance3D:
	return enemy.get_child(0) as MeshInstance3D


func test_both_kinds_are_capsules() -> void:
	for path in [CombatFixtures.CHASER, CombatFixtures.SHOOTER]:
		var body := _body_of(_enemy_from(path))
		assert_true(body.mesh is CapsuleMesh, path)


func test_the_kinds_differ_in_colour_and_height() -> void:
	var chaser := _body_of(_enemy_from(CombatFixtures.CHASER))
	var shooter := _body_of(_enemy_from(CombatFixtures.SHOOTER))
	var chaser_colour := (chaser.material_override as StandardMaterial3D).albedo_color
	var shooter_colour := (shooter.material_override as StandardMaterial3D).albedo_color
	assert_ne(chaser_colour, shooter_colour)
	assert_gt((shooter.mesh as CapsuleMesh).height, (chaser.mesh as CapsuleMesh).height * 1.4, "the shooter stands taller")


func test_the_body_stands_on_the_ground_under_the_hit_sphere() -> void:
	for path in [CombatFixtures.CHASER, CombatFixtures.SHOOTER]:
		var enemy := _enemy_from(path)
		var body := _body_of(enemy)
		var capsule := body.mesh as CapsuleMesh
		var feet := body.position.y - capsule.height * body.scale.y * 0.5
		assert_almost_eq(feet, -enemy.def.hit_radius, 0.0001, path)
		assert_lte(capsule.radius, enemy.def.hit_radius, "no wider than the hit sphere")


func test_a_wounded_enemy_shrinks_without_lifting_its_feet() -> void:
	var enemy := _enemy_from(CombatFixtures.CHASER)
	var body := _body_of(enemy)
	var capsule := body.mesh as CapsuleMesh
	enemy.take_damage(enemy.def.max_health * 0.5)
	assert_lt(body.scale.y, 1.0)
	assert_almost_eq(body.position.y - capsule.height * body.scale.y * 0.5, -enemy.def.hit_radius, 0.0001)


func test_the_hit_volume_is_unchanged() -> void:
	var chaser := _enemy_from(CombatFixtures.CHASER)
	var shooter := _enemy_from(CombatFixtures.SHOOTER)
	assert_eq(chaser.def.hit_radius, 0.45)
	assert_eq(shooter.def.hit_radius, 0.4)
	assert_eq(chaser.hit_center(), chaser.global_position)
