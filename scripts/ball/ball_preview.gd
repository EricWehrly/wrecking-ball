class_name BallPreview
extends Node3D
## Look-dev scene for the ball: the real ball with guns on a dark backdrop, slowly turning, with live keys for the
## shader's seams and a few of its tunables. It reads raw keys like the other dev scenes and is not part of the game.
##
## 1 2 3 4   guns: 0 / 12 / 50 / 120        W   warning 0 / 0.5 / 1        F   field strength 1 / 0.5 / 0.1
## P         pulse flash                    K   kick the membrane (landing)   J   kick the other way (jump)
## [ ]       bolt brightness                - =  bubble opacity            Space  spin on / off

const GUN_COUNTS := {KEY_1: 0, KEY_2: 12, KEY_3: 50, KEY_4: 120}
const WARNING_STEPS: Array[float] = [0.0, 0.5, 1.0]
const FIELD_STEPS: Array[float] = [1.0, 0.5, 0.1]
const SPIN_RADIANS_PER_SECOND := 0.5
const LABEL_REFRESH_SECONDS := 0.2
## Mirrors the shader's defaults for the two live tunables; the material only reports a value once it has been set.
const STARTING_TUNABLES := {&"bolt_gain": 1.8, &"opacity": 0.06}
const LOADOUT: Array[String] = [
	"res://resources/combat/gun_pistol.tres",
	"res://resources/combat/gun_pistol.tres",
	"res://resources/combat/gun_rifle.tres",
	"res://resources/combat/gun_cannon.tres",
]

@onready var _ball: Ball = $Ball
@onready var _rig: GunRig = $Ball/GunRig
@onready var _visual: BallVisual = $Ball/MeshInstance3D
@onready var _bolts: BallBolts = $Ball/FieldBolts
@onready var _camera: Camera3D = $Camera
@onready var _label: DevReadout = $Hud/Readout

var spinning: bool = true

var _specs: Array[GunSpec] = []
var _label_timer: float = 0.0
var _warning_step: int = 0
var _field_step: int = 0


func _ready() -> void:
	_ball.freeze = true
	for path in LOADOUT:
		_specs.append(load(path))
	set_guns(int(OS.get_environment("PREVIEW_GUNS")) if OS.has_environment("PREVIEW_GUNS") else GUN_COUNTS[KEY_2])
	if OS.has_environment("PREVIEW_WARNING"):
		_visual.set_warning(float(OS.get_environment("PREVIEW_WARNING")))
	if OS.has_environment("PREVIEW_FIELD"):
		_visual.set_field_strength(float(OS.get_environment("PREVIEW_FIELD")))
	if OS.has_environment("PREVIEW_SQUASH"):
		_visual.set_squash(float(OS.get_environment("PREVIEW_SQUASH")))
		_visual.set_wobble(0.5)
	_frame_ball()
	_refresh_label()


func _process(delta: float) -> void:
	_label_timer -= delta
	if _label_timer <= 0.0:
		_label_timer = LABEL_REFRESH_SECONDS
		_refresh_label()
	if spinning:
		_ball.rotate_y(SPIN_RADIANS_PER_SECOND * delta)
		_ball.rotate_x(SPIN_RADIANS_PER_SECOND * 0.4 * delta)


func set_guns(count: int) -> void:
	GunLoadout.remove_guns(_rig, _rig.attached_count())
	GunLoadout.add_guns(_ball, _rig, count, _specs)
	_frame_ball()


func tunable(parameter: StringName) -> float:
	var value: Variant = _material_of(parameter).get_shader_parameter(parameter)
	return value if value != null else STARTING_TUNABLES[parameter]


func set_tunable(parameter: StringName, value: float) -> void:
	_material_of(parameter).set_shader_parameter(parameter, value)


func _unhandled_key_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	if GUN_COUNTS.has(key_event.keycode):
		set_guns(GUN_COUNTS[key_event.keycode])
	elif key_event.keycode == KEY_W:
		_warning_step = (_warning_step + 1) % WARNING_STEPS.size()
		_visual.set_warning(WARNING_STEPS[_warning_step])
	elif key_event.keycode == KEY_F:
		_field_step = (_field_step + 1) % FIELD_STEPS.size()
		_visual.set_field_strength(FIELD_STEPS[_field_step])
	elif key_event.keycode == KEY_P:
		_visual.flash(1.0)
	elif key_event.keycode == KEY_BRACKETLEFT:
		set_tunable(&"bolt_gain", maxf(tunable(&"bolt_gain") - 0.3, 0.0))
	elif key_event.keycode == KEY_BRACKETRIGHT:
		set_tunable(&"bolt_gain", minf(tunable(&"bolt_gain") + 0.3, 6.0))
	elif key_event.keycode == KEY_K:
		_visual.kick(1.0)
	elif key_event.keycode == KEY_J:
		_visual.kick(-1.0)
	elif key_event.keycode == KEY_MINUS:
		set_tunable(&"opacity", maxf(tunable(&"opacity") - 0.05, 0.0))
	elif key_event.keycode == KEY_EQUAL:
		set_tunable(&"opacity", minf(tunable(&"opacity") + 0.05, 1.0))
	elif key_event.keycode == KEY_SPACE:
		spinning = not spinning
	_refresh_label()


func _material_of(parameter: StringName) -> ShaderMaterial:
	if parameter.begins_with("bolt_"):
		return _bolts.material_override as ShaderMaterial
	return _visual.get_surface_override_material(0) as ShaderMaterial


func _frame_ball() -> void:
	var distance := _rig.outer_radius() * 2.2 + 0.9
	_camera.global_position = _ball.global_position + Vector3(0.0, distance * 0.3, distance)
	_camera.look_at(_ball.global_position)


func _refresh_label() -> void:
	_label.text = "\n".join([
		"guns %d | bolts %d | field %.1f | warning %.1f | bolt gain %.1f | opacity %.2f" % [
			_rig.attached_count(), _bolts.pair_count, _visual.field_strength, _visual.warning, tunable(&"bolt_gain"),
			tunable(&"opacity"),
		],
		"1-4 guns  W warning  F field  P pulse  K/J kick  [ ] bolts  - = opacity  Space spin",
		"Tunables are the uniforms at the top of shaders/ball_magnet.gdshader and ball_bolts.gdshader.",
	])
