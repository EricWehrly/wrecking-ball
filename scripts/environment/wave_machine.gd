class_name WaveMachine
extends Node3D
## A sluice in the arena's outer wall: dormant and still until something sets it off (`trigger`),
## then its gate drops, water bursts out, and one wave front runs across the arena from it
## (`WaterWaves.add_front`). It re-arms after `RESET_SECONDS`.

const RESET_SECONDS := 6.0
const GATE_DROP := 1.4
const GATE_SECONDS := 0.35

## Where on the wall (angle round the arena ellipse, radians).
@export var theta := PI

var armed := true

var _gate: MeshInstance3D
var _reset_left := 0.0


func _ready() -> void:
	_place()
	_build_visual()


func _physics_process(delta: float) -> void:
	if not armed:
		_reset_left -= delta
		if _reset_left <= 0.0:
			armed = true
			_raise_gate()


## The water's way into the arena from this sluice.
func inward() -> Vector3:
	return ColosseumLayout.inward(theta)


## Sets it off: false while it's still resetting.
func trigger() -> bool:
	if not armed:
		return false
	armed = false
	_reset_left = RESET_SECONDS
	if WaterWaves.current != null:
		WaterWaves.current.call(&"add_front", global_position, inward())
	_drop_gate()
	WaterSplash.spawn(get_parent(), global_position + inward() * 0.8 + Vector3.UP * 0.2, 1.0)
	EventBus.emit(WaveReleased.new(self, global_position, inward()))
	return true


func _place() -> void:
	global_position = ColosseumLayout.point(theta, -0.2, RaftFrame.WATER_LEVEL)
	global_basis = Basis.looking_at(inward(), Vector3.UP)


func _drop_gate() -> void:
	if _gate == null:
		return
	var tween := create_tween()
	tween.tween_property(_gate, "position:y", 0.9 - GATE_DROP, GATE_SECONDS)


func _raise_gate() -> void:
	if _gate == null:
		return
	var tween := create_tween()
	tween.tween_property(_gate, "position:y", 0.9, GATE_SECONDS * 3.0)


func _build_visual() -> void:
	var opening := MeshInstance3D.new()
	opening.name = "Sluice"
	var opening_mesh := BoxMesh.new()
	opening_mesh.size = Vector3(3.2, 1.8, 0.6)
	opening.mesh = opening_mesh
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.05, 0.06, 0.06)
	dark.roughness = 0.9
	opening.material_override = dark
	opening.position = Vector3(0.0, 0.9, 0.25)
	add_child(opening)
	_gate = MeshInstance3D.new()
	_gate.name = "Gate"
	var gate_mesh := BoxMesh.new()
	gate_mesh.size = Vector3(3.0, 1.7, 0.12)
	_gate.mesh = gate_mesh
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color(0.55, 0.38, 0.18)
	bronze.metallic = 0.85
	bronze.roughness = 0.4
	_gate.material_override = bronze
	_gate.position = Vector3(0.0, 0.9, -0.1)
	add_child(_gate)
