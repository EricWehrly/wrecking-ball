class_name RagdollConfig
extends Resource
## The physics policy of a ragdoll: layers, damping, sleeping, joints, gravity. All of it is data so a spike run (or a
## dimension) can swap it without touching the rig.

enum JointStyle { SPEC, ALL_PIN, ALL_CONE_TWIST, ALL_SIX_DOF }
## ENGINE: the engine's gravity (also the right choice for any ragdoll in an unrotated world). GRAVITY_BODY: a toolkit
## `GravityBody` child per limb. BATCHED: `RagdollGravity` pushes one force per awake limb and puts a still doll to sleep.
enum GravityMode { ENGINE, GRAVITY_BODY, BATCHED }
## KEEP_STATIC: limbs stay as static bodies that still collide. GHOST: static and collision-free. BAKE: bodies and
## joints leave the physics world, the meshes stay where they lay.
enum FreezeMode { KEEP_STATIC, GHOST, BAKE }

const RAGDOLL_LAYER := 1 << 7
## Ground and ball (layer 1), obstacles (layer 3).
const WORLD_MASK := 0b101

@export var collide_with_other_ragdolls: bool = false
@export var linear_damp: float = 0.1
@export var angular_damp: float = 1.0
@export var can_sleep: bool = true
@export var continuous_cd: bool = false
@export var friction: float = 0.8
@export var bounce: float = 0.0
@export var joint_style: JointStyle = JointStyle.SPEC
@export var gravity_mode: GravityMode = GravityMode.ENGINE


func body_layer() -> int:
	return RAGDOLL_LAYER


func body_mask() -> int:
	return WORLD_MASK | (RAGDOLL_LAYER if collide_with_other_ragdolls else 0)
