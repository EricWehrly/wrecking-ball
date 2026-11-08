class_name RagdollGravity
extends Node
## Gravity for ragdoll limbs in one place: while the world channel's frame equals the project's gravity, limbs keep the
## engine's and this node does nothing. Otherwise it pushes one force per awake limb and, per doll, tests every
## CHECK_EVERY ticks whether the doll is still, then puts it to sleep (a force-driven body never sleeps on its own).

const CHANNEL := &"world"
const CHECK_EVERY := 6
const STILL_TICKS := 30
const STILL_SPEED_SQUARED := 0.03 * 0.03
const STILL_SPIN_SQUARED := 0.5 * 0.5
const ANGLE_TOLERANCE := 1e-6
const MAGNITUDE_TOLERANCE := 1e-6

static var _instance: RagdollGravity

var _rigs: Array[RagdollRig] = []
var _engine_mode: bool = true
var _last_frame: GravityFrame = GravityFrame.world_default()
var _tick: int = 0


func _init() -> void:
	process_physics_priority = -90


static func instance(tree: SceneTree) -> RagdollGravity:
	if _instance == null or not is_instance_valid(_instance):
		_instance = RagdollGravity.new()
		_instance.name = "RagdollGravity"
		tree.root.add_child.call_deferred(_instance)
	return _instance


static func existing() -> RagdollGravity:
	return _instance if _instance != null and is_instance_valid(_instance) else null


func register(rig: RagdollRig) -> void:
	if not _rigs.has(rig):
		_rigs.append(rig)
	rig.set_engine_gravity(_engine_mode)


func unregister(rig: RagdollRig) -> void:
	_rigs.erase(rig)


func registered_count() -> int:
	return _rigs.size()


func _physics_process(_delta: float) -> void:
	var frame := Gravity.channel_frame(CHANNEL)
	var wants_engine := frame.is_equal_approx(GravityFrame.world_default(), ANGLE_TOLERANCE, MAGNITUDE_TOLERANCE)
	var changed := not frame.is_equal_approx(_last_frame, ANGLE_TOLERANCE, MAGNITUDE_TOLERANCE)
	if wants_engine != _engine_mode:
		_engine_mode = wants_engine
		for rig in _rigs:
			rig.set_engine_gravity(wants_engine)
	elif changed:
		for rig in _rigs:
			rig.wake_all()
	_last_frame = frame
	if _engine_mode:
		return
	_tick += 1
	var acceleration := frame.acceleration()
	for index in _rigs.size():
		_rigs[index].apply_gravity(acceleration, (_tick + index) % CHECK_EVERY == 0)
