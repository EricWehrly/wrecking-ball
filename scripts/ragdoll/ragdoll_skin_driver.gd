class_name RagdollSkinDriver
extends Node
## Poses a character Skeleton3D from a RagdollRig's limbs: each mapped skeleton bone keeps its rest offset from the
## physics body that drives it (RagdollSkeletonMap). The skeleton is posed in world space, so its node must sit at the
## origin with no rotation. Unmapped bones follow their parents.

var skeleton: Skeleton3D
var rig: RagdollRig
var _links: Array[Dictionary] = []


func bind(p_skeleton: Skeleton3D, p_rig: RagdollRig, map: RagdollSkeletonMap, character_height: float) -> void:
	skeleton = p_skeleton
	rig = p_rig
	_links.clear()
	var scale := rig.spec.height / character_height
	var facing := Basis(Vector3.UP, PI) if map.character_faces_positive_z else Basis.IDENTITY
	var to_doll := Transform3D(facing.scaled(Vector3.ONE * scale), Vector3.ZERO)
	for index in skeleton.get_bone_count():
		var physics_bone := map.physics_bone_for(skeleton.get_bone_name(index))
		var limb := rig.body(physics_bone)
		if limb == null:
			continue
		var rest_body := Transform3D(Basis.IDENTITY, rig.bone_spec(physics_bone).joint_position)
		var offset := rest_body.affine_inverse() * to_doll * skeleton.get_bone_global_rest(index)
		_links.append({"bone": index, "body": limb, "offset": offset})


func linked_bone_count() -> int:
	return _links.size()


func _process(_delta: float) -> void:
	apply()


## Poses every linked bone now. Bones are stored parents first, which `set_bone_global_pose` relies on.
func apply() -> void:
	if skeleton == null or rig == null or rig.state == RagdollRig.State.PARKED:
		return
	var to_skeleton := skeleton.global_transform.affine_inverse()
	for link in _links:
		var limb: RigidBody3D = link.body
		skeleton.set_bone_global_pose(link.bone, to_skeleton * limb.get_global_transform_interpolated() * link.offset)
