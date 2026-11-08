class_name ControlScheme
extends Resource
## Resource defining a complete control configuration including input bindings and physics parameters.

@export var scheme_name: String = "Default"
@export_multiline var description: String = "Standard control scheme"

# Physics Parameters
@export_group("Movement Physics")
@export_range(5.0, 100.0, 0.5) var acceleration: float = 20.0
@export_range(5.0, 50.0, 0.5) var max_speed: float = 15.0
@export_range(0.0, 1.0, 0.01) var friction: float = 0.5
@export_range(10.0, 100.0, 0.5) var brake_force: float = 30.0
@export_range(0.0, 1.0, 0.01) var air_control: float = 0.3
## Steepest slope (degrees) the ball can climb; steeper slopes cancel uphill motion.
@export_range(20.0, 75.0, 1.0) var max_climb_angle: float = 45.0

@export_group("Advanced Physics")
@export_range(0.5, 3.0, 0.1) var gravity_scale: float = 1.0
@export_range(0.0, 1.0, 0.01) var angular_damping: float = 0.5
@export_range(0.0, 0.5, 0.01) var linear_damping: float = 0.2
@export_range(0.5, 2.0, 0.1) var turn_responsiveness: float = 1.0

@export_group("Bounce Settings")
@export_range(0.0, 1.0, 0.01) var default_bounce: float = 0.3
@export_range(1.0, 5.0, 0.1) var super_bounce_multiplier: float = 2.0

@export_group("Control Mode")
@export_enum("Force:0", "Velocity:1", "Hybrid:2", "Tank:3") var control_mode: int = 0

# Input bindings stored as dictionary of action -> Array[InputEvent]
var custom_bindings: Dictionary = {}


func get_preset_weighty() -> ControlScheme:
	var preset := ControlScheme.new()
	preset.scheme_name = "Weighty"
	preset.description = "Heavy, grounded feel with high friction"
	preset.acceleration = 15.0
	preset.max_speed = 12.0
	preset.friction = 0.7
	preset.brake_force = 40.0
	preset.gravity_scale = 1.2
	return preset


func get_preset_floaty() -> ControlScheme:
	var preset := ControlScheme.new()
	preset.scheme_name = "Floaty"
	preset.description = "Light, airy feel with low friction"
	preset.acceleration = 25.0
	preset.max_speed = 20.0
	preset.friction = 0.3
	preset.brake_force = 15.0
	preset.gravity_scale = 0.8
	return preset


func get_preset_arcade() -> ControlScheme:
	var preset := ControlScheme.new()
	preset.scheme_name = "Arcade"
	preset.description = "Fast, responsive arcade-style controls"
	preset.acceleration = 40.0
	preset.max_speed = 25.0
	preset.friction = 0.5
	preset.brake_force = 50.0
	preset.gravity_scale = 1.0
	return preset


func duplicate_scheme() -> ControlScheme:
	var copy := ControlScheme.new()
	copy.scheme_name = scheme_name + " (Copy)"
	copy.description = description
	copy.acceleration = acceleration
	copy.max_speed = max_speed
	copy.friction = friction
	copy.brake_force = brake_force
	copy.air_control = air_control
	copy.max_climb_angle = max_climb_angle
	copy.gravity_scale = gravity_scale
	copy.angular_damping = angular_damping
	copy.linear_damping = linear_damping
	copy.turn_responsiveness = turn_responsiveness
	copy.default_bounce = default_bounce
	copy.super_bounce_multiplier = super_bounce_multiplier
	copy.control_mode = control_mode
	copy.custom_bindings = custom_bindings.duplicate(true)
	return copy
