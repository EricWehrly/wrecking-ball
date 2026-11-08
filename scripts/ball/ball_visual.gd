class_name BallVisual
extends MeshInstance3D
## The ball's body mesh and the seam to its shaders: the membrane (`shaders/ball_magnet.gdshader`, this node) and the field
## bolts between guns (`shaders/ball_bolts.gdshader`, the sibling `FieldBolts`). Gameplay talks to the setters below;
## nothing else needs to know the shaders' uniform names. `GunRig` scales this node to the ball's gun-load radius.

const PULSE_DECAY_PER_SECOND := 3.0
const ATTACH_FLASH := 0.6
const BOND_SOURCE_NODE := "CombatController"
const BOLTS_NODE := "FieldBolts"
const SPRING_STIFFNESS := 90.0
const SPRING_DAMPING := 5.0
const SPRING_REST := 0.002
## Peak squash of a full-strength kick, before damping.
const KICK_PEAK_SQUASH := 0.6
const KICK_WOBBLE_DECAY_PER_SECOND := 1.6

var field_strength: float = 1.0
var warning: float = 0.0
var pulse: float = 0.0
var squash: float = 0.0
var squash_axis: Vector3 = Vector3.UP
var wobble_amount: float = 0.0

var _ball: Node3D
var _bond_source: CombatController
var _shown_pulse: float = 0.0
var _bolts: GeometryInstance3D
var _squash_velocity: float = 0.0
var _springing: bool = false


func _ready() -> void:
	_ball = get_parent() as Node3D
	_bond_source = _ball.get_node_or_null(BOND_SOURCE_NODE) as CombatController if _ball != null else null
	_bolts = _ball.get_node_or_null(BOLTS_NODE) as GeometryInstance3D if _ball != null else null
	EventBus.subscribe(GunAttached, _on_gun_attached)
	_push_field()


func _exit_tree() -> void:
	EventBus.unsubscribe(GunAttached, _on_gun_attached)


func _process(delta: float) -> void:
	_advance_spring(delta)
	if _bond_source != null:
		show_bond_ratio(_bond_source.bond_ratio())
	if pulse > 0.0:
		pulse = maxf(pulse - PULSE_DECAY_PER_SECOND * delta, 0.0)
	if not is_equal_approx(pulse, _shown_pulse):
		_shown_pulse = pulse
		_set_uniform(&"pulse", pulse)


## 0 is a dark ball, 1 is full glow.
func set_field_strength(value: float) -> void:
	field_strength = clampf(value, 0.0, 1.0)
	_set_uniform(&"field_strength", field_strength)


## 0 is the normal colour, 1 is fully shifted to red.
func set_warning(value: float) -> void:
	warning = clampf(value, 0.0, 1.0)
	_set_uniform(&"warning", warning)


## One-shot flash that fades on its own.
func flash(strength: float = 1.0) -> void:
	pulse = maxf(pulse, clampf(strength, 0.0, 1.0))


## Squash along `axis` (world space): positive flattens the ball along it and bulges it sideways, negative stretches. This
## sets the shape directly and stops any spring; `kick` is the springy way in.
func set_squash(amount: float, axis: Vector3 = Vector3.UP) -> void:
	_springing = false
	_squash_velocity = 0.0
	_apply_squash(clampf(amount, -1.0, 1.0), axis)


func set_wobble(amount: float) -> void:
	wobble_amount = clampf(amount, 0.0, 1.0)
	_set_uniform(&"wobble_amount", wobble_amount, false)


## A hit of the membrane's spring, for a landing (strength > 0, flattens first) or a jump (strength < 0, stretches first).
## The shape rings back to rest on its own and the ripple fades with it.
func kick(strength: float = 1.0, axis: Vector3 = Vector3.UP) -> void:
	squash_axis = axis.normalized() if axis.length_squared() > 0.0001 else Vector3.UP
	_set_uniform(&"squash_axis", squash_axis, false)
	_squash_velocity += strength * KICK_PEAK_SQUASH * sqrt(SPRING_STIFFNESS)
	set_wobble(maxf(wobble_amount, clampf(absf(strength), 0.0, 1.0)))
	_springing = true


func is_springing() -> bool:
	return _springing


## 1 is every bond fresh, 0 is every bond about to break.
func show_bond_ratio(ratio: float) -> void:
	var clamped := clampf(ratio, 0.0, 1.0)
	if not is_equal_approx(clamped, field_strength):
		set_field_strength(clamped)
		set_warning(1.0 - clamped)


func _push_field() -> void:
	set_field_strength(field_strength)
	set_warning(warning)
	_apply_squash(squash, squash_axis)
	set_wobble(wobble_amount)


func _apply_squash(amount: float, axis: Vector3) -> void:
	squash = amount
	squash_axis = axis.normalized() if axis.length_squared() > 0.0001 else Vector3.UP
	_set_uniform(&"squash", squash, false)
	_set_uniform(&"squash_axis", squash_axis, false)


func _advance_spring(delta: float) -> void:
	if not _springing:
		return
	_squash_velocity += (-SPRING_STIFFNESS * squash - SPRING_DAMPING * _squash_velocity) * delta
	_apply_squash(clampf(squash + _squash_velocity * delta, -1.0, 1.0), squash_axis)
	set_wobble(maxf(wobble_amount - KICK_WOBBLE_DECAY_PER_SECOND * delta, 0.0))
	if absf(squash) < SPRING_REST and absf(_squash_velocity) < SPRING_REST and wobble_amount <= 0.0:
		_springing = false
		_apply_squash(0.0, squash_axis)


func _set_uniform(uniform_name: StringName, value: Variant, to_bolts: bool = true) -> void:
	set_instance_shader_parameter(uniform_name, value)
	if to_bolts and _bolts != null:
		_bolts.set_instance_shader_parameter(uniform_name, value)


func _on_gun_attached(event: GunAttached) -> void:
	if event.ball == _ball:
		flash(ATTACH_FLASH)
