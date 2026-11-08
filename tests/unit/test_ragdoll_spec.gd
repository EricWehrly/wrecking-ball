extends GutTest
## The humanoid data tables: counts, parent order, mass, and that every size is a usable rig.

const COUNTS := [1, 3, 6, 11, 15, 22]


func test_each_size_has_that_many_physical_bones() -> void:
	for count in COUNTS:
		var spec := RagdollSpec.humanoid(count)
		assert_eq(spec.physical_bones().size(), count, "bones in the %d-bone rig" % count)


func test_parents_come_before_children_and_exist() -> void:
	for count in COUNTS:
		var seen: Dictionary = {}
		for bone in RagdollSpec.humanoid(count).bones:
			if bone.parent != &"":
				assert_true(seen.has(bone.parent), "%s has its parent %s before it in the %d-bone rig" % [bone.bone_name, bone.parent, count])
			seen[bone.bone_name] = true


func test_bone_names_are_unique() -> void:
	for count in COUNTS:
		var names: Dictionary = {}
		for bone in RagdollSpec.humanoid(count).bones:
			assert_false(names.has(bone.bone_name), "%s repeated in the %d-bone rig" % [bone.bone_name, count])
			names[bone.bone_name] = true


func test_masses_add_up_to_the_total_unless_the_floor_applies() -> void:
	for count in COUNTS:
		var spec := RagdollSpec.humanoid(count, 1.2, 6.0)
		var total := 0.0
		for bone in spec.physical_bones():
			total += spec.bone_mass(bone)
			assert_gte(spec.bone_mass(bone), RagdollSpec.MIN_BODY_MASS)
		assert_almost_eq(total, 6.0, 0.6, "%d-bone rig mass" % count)


func test_height_scales_the_rig() -> void:
	var short := RagdollSpec.humanoid(11, 0.6)
	var tall := RagdollSpec.humanoid(11, 1.2)
	assert_almost_eq(tall.bones[2].joint_position.y, short.bones[2].joint_position.y * 2.0, 0.001)


func test_shapes_and_meshes_are_shared_between_calls() -> void:
	var spec := RagdollSpec.humanoid(11)
	var bone := spec.bones[0]
	assert_same(spec.shape_for(bone), spec.shape_for(bone))
	assert_same(spec.mesh_for(bone), spec.mesh_for(bone))
