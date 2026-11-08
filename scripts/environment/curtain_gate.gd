@tool
class_name CurtainGate
extends Node3D
## Monumental arch with two heavy hanging curtains that gate the next room.
## Origin: centre of the opening at the water line, on the facade's front plane; the arena is on +Z,
## the passage runs PASSAGE_DEPTH metres to -Z. Opening: OPENING_HALF_WIDTH * 2 wide, apex at
## SPRING_Y + OPENING_HALF_WIDTH above the water; clear width when open is about CLEAR_HALF_WIDTH_OPEN * 2.

const OPENING_HALF_WIDTH: float = 10.0
const FACADE_HALF_WIDTH: float = 17.25
const SPRING_Y: float = 10.5
const FACADE_TOP: float = 37.0
const FOUNDATION_Y: float = -5.5
const PASSAGE_DEPTH: float = 26.0
const CURTAIN_Z: float = -1.0
const CURTAIN_TOP: float = 21.2
const CURTAIN_BOTTOM: float = 0.12
const CURTAIN_HALF_WIDTH: float = 10.35
const CLEAR_HALF_WIDTH_OPEN: float = 8.0

const STONE_MATERIAL: Material = preload("res://resources/environment/stone_material.tres")
const CURTAIN_MATERIAL: Material = preload("res://resources/environment/curtain_material.tres")

@export_range(0.0, 1.0) var open_amount: float = 0.0: set = set_open_amount

var _tween: Tween
var _agitation: float = 0.0
var _curtains: Array[MeshInstance3D] = []


func _ready() -> void:
	_build_architecture()
	_build_curtains()
	_push_curtain_parameters()


func open(seconds: float) -> void:
	_animate_to(1.0, seconds)


func close(seconds: float) -> void:
	_animate_to(0.0, seconds)


func is_open() -> bool:
	return open_amount >= 0.999


func is_closed() -> bool:
	return open_amount <= 0.001


func set_open_amount(value: float) -> void:
	open_amount = clampf(value, 0.0, 1.0)
	_push_curtain_parameters()


func _animate_to(target: float, seconds: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if seconds <= 0.0:
		_agitation = 0.0
		set_open_amount(target)
		return
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_method(set_open_amount, open_amount, target, seconds) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(_set_agitation, 1.0, 0.0, seconds * 1.8) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_agitation(value: float) -> void:
	_agitation = value
	_push_curtain_parameters()


func _push_curtain_parameters() -> void:
	for curtain: MeshInstance3D in _curtains:
		curtain.set_instance_shader_parameter(&"open_amount", open_amount)
		curtain.set_instance_shader_parameter(&"agitation", _agitation)


func _build_curtains() -> void:
	var height: float = CURTAIN_TOP - CURTAIN_BOTTOM
	var plane: PlaneMesh = PlaneMesh.new()
	plane.orientation = PlaneMesh.FACE_Z
	plane.size = Vector2(CURTAIN_HALF_WIDTH, height)
	plane.subdivide_width = 56
	plane.subdivide_depth = 40
	plane.center_offset = Vector3(CURTAIN_HALF_WIDTH * 0.5, -height * 0.5, 0.0)
	for side: float in [-1.0, 1.0]:
		var curtain: MeshInstance3D = MeshInstance3D.new()
		curtain.name = "CurtainLeft" if side < 0.0 else "CurtainRight"
		curtain.mesh = plane
		curtain.material_override = CURTAIN_MATERIAL
		curtain.extra_cull_margin = 4.0
		var basis: Basis = Basis.IDENTITY if side < 0.0 else Basis(Vector3.UP, PI)
		curtain.transform = Transform3D(basis, Vector3(side * CURTAIN_HALF_WIDTH, CURTAIN_TOP, CURTAIN_Z))
		add_child(curtain)
		_curtains.append(curtain)


func _build_architecture() -> void:
	var buffer: EnvMeshBuffer = EnvMeshBuffer.new()
	ColosseumMeshKit.add_arch_wall(buffer, FACADE_HALF_WIDTH, FOUNDATION_Y, FACADE_TOP, SPRING_Y,
		OPENING_HALF_WIDTH, PASSAGE_DEPTH, 32, true, Color(0.58, 0.56, 0.52))
	var back_z: float = -PASSAGE_DEPTH
	buffer.add_quad(Vector3(-FACADE_HALF_WIDTH, FACADE_TOP, 0.0), Vector3(FACADE_HALF_WIDTH, FACADE_TOP, 0.0),
		Vector3(FACADE_HALF_WIDTH, FACADE_TOP, back_z), Vector3(-FACADE_HALF_WIDTH, FACADE_TOP, back_z), Vector3.UP)
	for side: float in [-1.0, 1.0]:
		var x: float = side * FACADE_HALF_WIDTH
		buffer.add_quad(Vector3(x, FOUNDATION_Y, 0.0), Vector3(x, FACADE_TOP, 0.0),
			Vector3(x, FACADE_TOP, back_z), Vector3(x, FOUNDATION_Y, back_z), Vector3(side, 0.0, 0.0))
	_add_facade_ornament(buffer)
	var architecture: MeshInstance3D = ColosseumMeshKit.mesh_instance(buffer.to_mesh(), STONE_MATERIAL)
	architecture.name = "Architecture"
	add_child(architecture)


func _add_facade_ornament(buffer: EnvMeshBuffer) -> void:
	var entablature_y: float = SPRING_Y + OPENING_HALF_WIDTH + 2.7
	for x: float in [-15.6, -11.7, 11.7, 15.6]:
		buffer.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(x, FOUNDATION_Y, 0.0)), 0.85, 0.75,
			entablature_y - FOUNDATION_Y - 1.0, 10, false, PI)
		buffer.add_box(Transform3D(Basis.IDENTITY, Vector3(x, entablature_y - 0.5, 0.45)), Vector3(2.3, 1.0, 1.5))
		buffer.add_box(Transform3D(Basis.IDENTITY, Vector3(x, SPRING_Y - 0.3 + 0.0, 0.0)), Vector3(2.4, 0.5, 2.0))
	buffer.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, entablature_y + 0.9, 0.7)),
		Vector3(FACADE_HALF_WIDTH * 2.0 + 1.2, 1.8, 1.4))
	buffer.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, entablature_y + 2.05, 1.0)),
		Vector3(FACADE_HALF_WIDTH * 2.0 + 1.8, 0.5, 2.0))
	buffer.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, FACADE_TOP - 0.5, 0.5)),
		Vector3(FACADE_HALF_WIDTH * 2.0 + 0.8, 1.0, 1.0))
	buffer.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 30.5, 0.2)), Vector3(17.0, 7.0, 0.4))
	buffer.tint = Color(0.82, 0.78, 0.72)
	buffer.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 30.5, 0.3)), Vector3(15.6, 5.6, 0.4))
	buffer.tint = Color.WHITE
	for x: float in [-5.0, -2.5, 0.0, 2.5, 5.0]:
		buffer.add_box(Transform3D(Basis.IDENTITY, Vector3(x, 30.5 + (0.9 if int(absf(x)) % 5 == 0 else -0.9), 0.55)),
			Vector3(1.6, 0.9, 0.2))
	var keystone_y: float = SPRING_Y + OPENING_HALF_WIDTH
	buffer.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, keystone_y + 0.6, 0.45)), Vector3(1.8, 2.6, 0.9))
	var outer_radius: float = OPENING_HALF_WIDTH + 1.1
	var steps: int = 28
	for step: int in steps:
		var a0: float = PI * float(step) / float(steps)
		var a1: float = PI * float(step + 1) / float(steps)
		var d0: Vector3 = Vector3(cos(a0), sin(a0), 0.0)
		var d1: Vector3 = Vector3(cos(a1), sin(a1), 0.0)
		var centre: Vector3 = Vector3(0.0, SPRING_Y, 0.35)
		var inner0: Vector3 = centre + d0 * OPENING_HALF_WIDTH
		var inner1: Vector3 = centre + d1 * OPENING_HALF_WIDTH
		var outer0: Vector3 = centre + d0 * outer_radius
		var outer1: Vector3 = centre + d1 * outer_radius
		buffer.add_quad(inner0, outer0, outer1, inner1, Vector3.BACK)
		var back: Vector3 = Vector3.FORWARD * 0.35
		buffer.add_quad(outer0, outer1, outer1 + back, outer0 + back, (d0 + d1).normalized())
		buffer.add_quad(inner0, inner1, inner1 + back, inner0 + back, -(d0 + d1).normalized())
	for side: float in [-1.0, 1.0]:
		var band_centre: float = side * (OPENING_HALF_WIDTH + FACADE_HALF_WIDTH) * 0.5
		buffer.add_box(Transform3D(Basis.IDENTITY, Vector3(band_centre, SPRING_Y - 0.25, 0.15)),
			Vector3(FACADE_HALF_WIDTH - OPENING_HALF_WIDTH, 0.5, 0.3))
