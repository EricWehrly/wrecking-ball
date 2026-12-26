class_name BodyLean
extends Node
## The hero's body goes with a hard-swinging ball: once the chain's pull (`WreckingRig.pull`) gets
## past `LEAN_FROM_FORCE`, her model tips toward it about her feet and her hips shift that way,
## up to `MAX_LEAN` at `FULL_LEAN_FORCE`. Her feet stay planted (the leg IK holds them), and she
## doesn't move. The camera's focus shifts a little the same way, sideways only
## (`RaftWalker.focus_offset`).

const LEAN_FROM_FORCE := 60.0
const FULL_LEAN_FORCE := 350.0
const MAX_LEAN := deg_to_rad(18.0)
const HIP_SHIFT := 0.12
const CAMERA_SHIFT := 0.4
## How fast the lean follows the pull (1/s).
const LEAN_RATE := 6.0

var walker: RaftWalker
var rig: WreckingRig
var model: Node3D
## Where the body leans now, along the surface (world space; length 0..1 of full lean).
var lean := Vector3.ZERO

var _rest: Transform3D


static func attach(p_walker: RaftWalker, p_rig: WreckingRig, p_model: Node3D) -> BodyLean:
	var body := BodyLean.new()
	body.name = "BodyLean"
	body.walker = p_walker
	body.rig = p_rig
	body.model = p_model
	body._rest = p_model.transform
	body.process_physics_priority = 50
	p_walker.add_child(body)
	return body


func _physics_process(delta: float) -> void:
	tick(BoardedSlowMotion.hero_delta(delta))


## One tick (public so tests can step it).
func tick(delta: float) -> void:
	if walker == null or rig == null or model == null:
		return
	var pull := rig.pull()
	var along_surface := RaftFrame.tangent(pull, walker.up())
	var amount := clampf((pull.length() - LEAN_FROM_FORCE) / (FULL_LEAN_FORCE - LEAN_FROM_FORCE), 0.0, 1.0)
	var wanted := along_surface * amount if not walker.airborne else Vector3.ZERO
	lean = lean.lerp(wanted, 1.0 - exp(-LEAN_RATE * delta))
	_pose_model()
	walker.focus_offset = RaftFrame.tangent(lean, walker.up()) * lean.length() * CAMERA_SHIFT


func _pose_model() -> void:
	var local := walker.global_basis.orthonormalized().inverse() * lean
	local.y = 0.0
	var panic := walker.panic_tip()
	if local.length_squared() < 1e-8:
		model.transform = Transform3D(panic * _rest.basis, _rest.origin)
		return
	var axis := Vector3.UP.cross(local.normalized())
	var tip := Basis(axis, MAX_LEAN * minf(local.length(), 1.0))
	model.transform = Transform3D(panic * tip * _rest.basis, _rest.origin + local * HIP_SHIFT)
