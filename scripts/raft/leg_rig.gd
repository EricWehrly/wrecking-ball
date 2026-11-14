class_name LegRig
extends Node
## Puts a walker's model's legs on its `FootPlanner`'s feet: two-bone IK from thigh to foot on the
## skeleton, knees bent forward over the toes. Runs after the walker and its raft have moved.

## The ankle sits this far above where the foot touches the surface (m).
const ANKLE_HEIGHT := 0.08
## Knee poles in the walker's frame (x per side, y up, -z forward).
const KNEE_POLE := Vector3(0.12, 0.55, -0.8)

var walker: RaftWalker
var planner := FootPlanner.new()
## The hero keeps full speed in slow-motion; so do her feet.
var on_hero_time := false

var _targets: Array[Node3D] = []


## Adds leg IK for `p_walker` on `skeleton` (bones thigh_/calf_/foot_ l and r).
static func attach(p_walker: RaftWalker, skeleton: Skeleton3D, p_on_hero_time: bool = false) -> LegRig:
	var rig := LegRig.new()
	rig.name = "LegRig"
	rig.walker = p_walker
	rig.on_hero_time = p_on_hero_time
	rig.process_physics_priority = 100
	p_walker.add_child(rig)
	var ik := TwoBoneIK3D.new()
	ik.name = "LegIK"
	skeleton.add_child(ik)
	ik.set_setting_count(2)
	for index in 2:
		var side := "l" if index == 0 else "r"
		var sign := -1.0 if index == 0 else 1.0
		var target := Node3D.new()
		target.name = "FootTarget_" + side
		target.top_level = true
		rig.add_child(target)
		rig._targets.append(target)
		var pole := Node3D.new()
		pole.name = "KneePole_" + side
		pole.position = Vector3(KNEE_POLE.x * sign, KNEE_POLE.y, KNEE_POLE.z)
		p_walker.add_child(pole)
		ik.set_root_bone_name(index, "thigh_" + side)
		ik.set_middle_bone_name(index, "calf_" + side)
		ik.set_end_bone_name(index, "foot_" + side)
		ik.set_target_node(index, ik.get_path_to(target))
		ik.set_pole_node(index, ik.get_path_to(pole))
	rig._place_targets()
	return rig


func _physics_process(delta: float) -> void:
	if walker == null:
		return
	planner.update(walker, BoardedSlowMotion.hero_delta(delta) if on_hero_time else delta)
	_place_targets()


func _place_targets() -> void:
	if walker == null or _targets.size() < 2:
		return
	for index in 2:
		var foot := planner.foot_position(index)
		if foot == Vector3.ZERO:
			planner.update(walker, 0.0)
			foot = planner.foot_position(index)
		_targets[index].global_position = foot + walker.up() * ANKLE_HEIGHT
