extends GutTest
## A generated human on the UE4-named skeleton follows the 11-bone ragdoll through the committed mapping.

const HUMAN := "res://assets/characters/bruiser.glb"
const MAP := "res://resources/ragdoll/game_engine_to_humanoid_11.tres"
const SKELETON_BONES := 53

var _world: Node3D


func before_each() -> void:
	_world = Node3D.new()
	add_child_autofree(_world)
	_world.add_child(load("res://scenes/environment/ground.tscn").instantiate())


func _load_human() -> Node3D:
	var state := GLTFState.new()
	var document := GLTFDocument.new()
	assert_eq(document.append_from_file(HUMAN, state), OK, "the human loads")
	var root := document.generate_scene(state) as Node3D
	_world.add_child(root)
	return root


func _first_skeleton(root: Node) -> Skeleton3D:
	return root.find_children("*", "Skeleton3D", true, false)[0]


func test_the_map_names_only_bones_that_exist_on_the_skeleton() -> void:
	var skeleton := _first_skeleton(_load_human())
	assert_eq(skeleton.get_bone_count(), SKELETON_BONES)
	var map: RagdollSkeletonMap = load(MAP)
	for physics_bone in map.driven_bones:
		for bone_name in map.driven_bones[physics_bone]:
			assert_ne(skeleton.find_bone(bone_name), -1, "%s exists" % bone_name)


func test_every_physics_bone_of_the_rig_is_mapped() -> void:
	var map: RagdollSkeletonMap = load(MAP)
	for bone in RagdollSpec.humanoid(11).physical_bones():
		assert_true(map.driven_bones.has(bone.bone_name), "%s drives something" % bone.bone_name)


func test_the_skeleton_follows_the_limbs_rigidly() -> void:
	var root := _load_human()
	var skeleton := _first_skeleton(root)
	var rig := RagdollRig.create(RagdollSpec.humanoid(11), RagdollConfig.new())
	autofree(rig)
	var driver := RagdollSkinDriver.new()
	add_child_autofree(driver)
	driver.bind(skeleton, rig, load(MAP), 1.3)
	assert_eq(driver.linked_bone_count(), 20)
	rig.activate(_world, Transform3D(Basis.IDENTITY, Vector3(0, 0.2, 0)), Vector3(0, 0, -12))
	driver.apply()
	var head_index := skeleton.find_bone("head")
	var head_body := rig.body(&"head")
	var initial_gap := skeleton.get_bone_global_pose(head_index).origin.distance_to(head_body.global_position)
	for tick in 20:
		await get_tree().physics_frame
	driver.apply()
	var gap := skeleton.get_bone_global_pose(head_index).origin.distance_to(head_body.global_position)
	assert_gt(head_body.global_position.distance_to(Vector3(0, 1.0, 0)), 0.3, "the head moved")
	assert_almost_eq(gap, initial_gap, 0.15, "the head bone stays attached to the head limb")
