extends GutTest
## Gun models: type to model data, barrel orientation and muzzle, triangle budget, one shared material, wear tint.

const TRIANGLE_BUDGET := 300
const GUN_SPECS: Array[String] = [CombatFixtures.PISTOL, CombatFixtures.RIFLE, CombatFixtures.CANNON]

var _arena: CombatFixtures.Arena


func before_each() -> void:
	_arena = CombatFixtures.arena(self)


func after_each() -> void:
	EventBus.reset()


func _gun_of(spec_path: String) -> Gun:
	var gun := Gun.new()
	gun.spec = CombatFixtures.spec(spec_path)
	_arena.world.add_child(gun)
	return gun


func _mesh_instances(node: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for child in node.get_children():
		if child is MeshInstance3D:
			found.append(child)
		found.append_array(_mesh_instances(child))
	return found


func test_every_gun_type_maps_to_its_own_model() -> void:
	var models: Dictionary = {}
	for path in GUN_SPECS:
		var spec := CombatFixtures.spec(path)
		assert_not_null(spec.model, "%s has a model" % spec.gun_type)
		models[spec.model.resource_path] = true
	assert_eq(models.size(), GUN_SPECS.size(), "one model per type")


func test_each_model_is_low_poly_with_a_muzzle_ahead_of_the_mount() -> void:
	for path in GUN_SPECS:
		var spec := CombatFixtures.spec(path)
		var model := spec.model.instantiate() as Node3D
		add_child_autofree(model)
		var triangles := 0
		for mesh_instance in _mesh_instances(model):
			triangles += mesh_instance.mesh.get_faces().size() / 3
		assert_gt(triangles, 0, "%s has geometry" % spec.gun_type)
		assert_lt(triangles, TRIANGLE_BUDGET, "%s triangle budget" % spec.gun_type)
		var muzzle := model.get_node_or_null("Muzzle") as Node3D
		assert_not_null(muzzle, "%s has a Muzzle node" % spec.gun_type)
		assert_lt(muzzle.position.z, -0.1, "%s barrel points along -Z" % spec.gun_type)
		assert_almost_eq(muzzle.position.x, 0.0, 0.001)
		assert_almost_eq(muzzle.position.y, 0.0, 0.001)


func test_a_model_gun_points_its_barrel_outward_along_the_sockets_plus_y() -> void:
	for path in GUN_SPECS:
		var gun := _gun_of(path)
		assert_true(gun.has_model(), "%s uses its model" % gun.spec.gun_type)
		var muzzle := gun.muzzle_position()
		assert_gt(muzzle.y, 0.1, "%s muzzle is out along +Y" % gun.spec.gun_type)
		assert_almost_eq(muzzle.x, 0.0, 0.001)
		assert_almost_eq(muzzle.z, 0.0, 0.001)


func test_the_model_sits_on_the_ball_not_inside_the_gun_box() -> void:
	var gun := _gun_of(CombatFixtures.PISTOL)
	var model := gun.get_node("Model") as Node3D
	assert_almost_eq(model.position.y, -gun.spec.size.y * 0.5, 0.0001, "rear of the model at the bottom of the gun's box")


func test_a_gun_without_a_model_keeps_the_greybox_box_and_old_muzzle() -> void:
	var gun := Gun.new()
	_arena.world.add_child(gun)
	assert_false(gun.has_model())
	assert_true(gun.get_child(0) is MeshInstance3D)
	assert_eq(gun.muzzle_position(), Gun.GREYBOX_MUZZLE)


func test_all_model_guns_share_one_material() -> void:
	var materials: Dictionary = {}
	for path in GUN_SPECS:
		for mesh_instance in _mesh_instances(_gun_of(path).get_node("Model")):
			materials[mesh_instance.material_override] = true
	assert_eq(materials.size(), 1, "one material for every gun mesh")
	assert_not_null(materials.keys()[0])


func test_presentation_flashes_at_the_models_muzzle() -> void:
	var gun := _gun_of(CombatFixtures.RIFLE)
	var presentation := GunPresentation.new()
	gun.add_child(presentation)
	presentation.play_shot(Vector3.ONE, Color.WHITE, false)
	assert_true(presentation.is_flashing())
	assert_eq(presentation._flash.position, gun.muzzle_position())


func test_bond_wear_tints_a_model_gun_through_the_shader_not_a_new_material() -> void:
	var gun := _gun_of(CombatFixtures.PISTOL)
	var presentation := GunPresentation.new()
	gun.add_child(presentation)
	var model_meshes := _mesh_instances(gun.get_node("Model"))
	presentation.show_bond_ratio(0.25)
	for mesh_instance in model_meshes:
		assert_almost_eq(float(mesh_instance.get_instance_shader_parameter(&"wear")), 0.75, 0.0001)
		assert_eq(mesh_instance.material_override, Gun.SHARED_MATERIAL)
	presentation.show_bond_ratio(1.0)
	for mesh_instance in model_meshes:
		assert_eq(float(mesh_instance.get_instance_shader_parameter(&"wear")), 0.0)


func test_a_model_gun_attaches_and_bonds_like_any_other() -> void:
	var gun := CombatFixtures.gun_facing(_arena, Vector3.UP, CombatFixtures.spec(CombatFixtures.CANNON))
	assert_eq(gun.state, Gun.State.ATTACHED)
	assert_true(gun.has_model())
	assert_true(_arena.combat.bonds.has(gun))
	assert_eq(_arena.rig.attached_count(), 1)
