class_name PlayerCharacter
extends RefCounted
## The MakeHuman player on a raft walker, posed by IK only (no authored clips): the right (chain)
## arm reaches for the wrecking rig's hand, the left hangs at the hip. Elbow poles sit out to each
## side and behind so the elbows bend outward and down.

const MODEL_PATH := "res://assets/characters/arena/player.glb"


## Returns false (and adds nothing) when the model is missing.
static func attach(walker: RaftWalker, rig: WreckingRig) -> bool:
	if not ResourceLoader.exists(MODEL_PATH):
		return false
	var model := (load(MODEL_PATH) as PackedScene).instantiate() as Node3D
	model.name = "Character"
	model.rotation.y = PI
	walker.add_child(model)
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		model.queue_free()
		return false
	var skeleton := skeletons[0] as Skeleton3D
	var left_rest := _marker(walker, "LeftHandRest", Vector3(-0.32, 0.9, -0.06))
	var right_pole := _marker(walker, "RightElbowPole", Vector3(0.9, 1.0, 0.4))
	var left_pole := _marker(walker, "LeftElbowPole", Vector3(-0.7, 1.1, 0.5))
	var ik := TwoBoneIK3D.new()
	ik.name = "ArmIK"
	skeleton.add_child(ik)
	ik.set_setting_count(2)
	_setup_arm(ik, 0, "r", rig.hand_marker(), right_pole)
	_setup_arm(ik, 1, "l", left_rest, left_pole)
	rig.set_stand_in_arm_visible(false)
	LegRig.attach(walker, skeleton, true)
	BodyLean.attach(walker, rig, model)
	return true


static func _setup_arm(ik: TwoBoneIK3D, index: int, side: String, target: Node3D, pole: Node3D) -> void:
	ik.set_root_bone_name(index, "upperarm_" + side)
	ik.set_middle_bone_name(index, "lowerarm_" + side)
	ik.set_end_bone_name(index, "hand_" + side)
	ik.set_target_node(index, ik.get_path_to(target))
	ik.set_pole_node(index, ik.get_path_to(pole))


static func _marker(parent: Node3D, marker_name: String, local_position: Vector3) -> Node3D:
	var marker := Node3D.new()
	marker.name = marker_name
	marker.position = local_position
	parent.add_child(marker)
	return marker
