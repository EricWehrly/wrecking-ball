class_name FootPlanner
extends RefCounted
## Where a walker's two feet are. A planted foot is pinned to the ball's surface (kept in the
## ball's own frame, so it rolls with it); when it drifts further than `STEP_TRIGGER` from its spot
## under the hip, it steps there in an arc, one foot at a time. Jogging a ball on the spot is the
## ball carrying the feet back and the feet stepping forward again. Heels locked, it stands wide
## and doesn't step. In the air the feet tuck up under the hips and plant again on landing.

const HALF_STANCE := 0.11
const LOCKED_HALF_STANCE := 0.2
const STEP_TRIGGER := 0.2
const STEP_SECONDS := 0.18
const STEP_LIFT := 0.14
## A step lands this share of a step's travel ahead, so a walking foot doesn't land behind.
const STEP_LEAD := 0.6
## Tucked foot, in the body's frame (x per side, y up, z back).
const TUCK := Vector3(0.12, 0.3, 0.08)

class Foot:
	var planted := false
	var stepping := false
	var progress := 0.0
	var from_world := Vector3.ZERO
	var local := Vector3.ZERO
	var world := Vector3.ZERO

var _feet: Array[Foot] = [Foot.new(), Foot.new()]
var _raft: RaftFrame
var _steps := 0


func foot_position(index: int) -> Vector3:
	return _feet[index].world


func is_planted(index: int) -> bool:
	return _feet[index].planted and not _feet[index].stepping


func steps_taken() -> int:
	return _steps


## Distance between the feet's spots, across the body.
func stance_width(walker: RaftWalker) -> float:
	return 2.0 * (LOCKED_HALF_STANCE if walker.heels_locked() else HALF_STANCE)


func update(walker: RaftWalker, delta: float) -> void:
	var raft := walker.raft
	if raft == null or walker.airborne or walker.is_in_water():
		_tuck(walker)
		return
	if raft != _raft:
		_raft = raft
		for foot in _feet:
			foot.planted = false
	var homes: Array[Vector3] = [_home(walker, 0), _home(walker, 1)]
	for index in 2:
		var foot := _feet[index]
		if not foot.planted:
			_plant(foot, homes[index])
	for index in 2:
		_advance(_feet[index], delta)
	if walker.heels_locked() or _feet[0].stepping or _feet[1].stepping:
		return
	var worst := -1
	var worst_drift := STEP_TRIGGER
	for index in 2:
		var drift := _feet[index].world.distance_to(homes[index])
		if drift > worst_drift:
			worst_drift = drift
			worst = index
	if worst >= 0:
		_start_step(walker, _feet[worst], homes[worst])


func _home(walker: RaftWalker, index: int) -> Vector3:
	var side := -1.0 if index == 0 else 1.0
	var half := LOCKED_HALF_STANCE if walker.heels_locked() else HALF_STANCE
	return walker.raft.surface_point(walker.global_position + walker.right() * side * half)


func _plant(foot: Foot, at: Vector3) -> void:
	foot.planted = true
	foot.stepping = false
	foot.local = _raft.global_transform.affine_inverse() * at
	foot.world = _raft.surface_point(at)


func _start_step(walker: RaftWalker, foot: Foot, home: Vector3) -> void:
	var lead := walker.velocity * STEP_SECONDS * STEP_LEAD
	foot.stepping = true
	foot.progress = 0.0
	foot.from_world = foot.world
	foot.local = _raft.global_transform.affine_inverse() * _raft.surface_point(home + lead)
	_steps += 1


func _advance(foot: Foot, delta: float) -> void:
	var target := _raft.surface_point(_raft.global_transform * foot.local)
	if not foot.stepping:
		foot.world = target
		return
	foot.progress = minf(foot.progress + delta / STEP_SECONDS, 1.0)
	var up := _raft.up_at(target)
	foot.world = _raft.surface_point(foot.from_world.lerp(target, foot.progress)) + up * sin(PI * foot.progress) * STEP_LIFT
	if foot.progress >= 1.0:
		foot.stepping = false
		foot.world = target


func _tuck(walker: RaftWalker) -> void:
	var body := walker.global_basis.orthonormalized()
	for index in 2:
		var foot := _feet[index]
		var side := -1.0 if index == 0 else 1.0
		foot.planted = false
		foot.stepping = false
		foot.world = walker.global_position + body * Vector3(TUCK.x * side, TUCK.y, TUCK.z)
