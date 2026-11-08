class_name RagdollSkeletonMap
extends Resource
## Which bones of a character skeleton each physics bone of a ragdoll drives. Skeleton bones not listed (fingers, toes,
## the root) keep their local rest pose and follow their parent.

## Physics bone name -> PackedStringArray of skeleton bone names it drives.
@export var driven_bones: Dictionary = {}
## glTF characters face +Z, the doll spec faces -Z.
@export var character_faces_positive_z: bool = true


func physics_bone_for(skeleton_bone: StringName) -> StringName:
	for physics_bone: StringName in driven_bones:
		if skeleton_bone in driven_bones[physics_bone]:
			return physics_bone
	return &""
