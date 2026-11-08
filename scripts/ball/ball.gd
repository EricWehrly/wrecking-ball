class_name Ball
extends "res://addons/edub_toolkit/controllers/ball.gd"
## Game-specific ball with active bounce mechanics and visual feedback.
## @TODO @VFX: Add ball deformation (squash/stretch) when bouncing/landing
## Could use AnimationPlayer to scale mesh: (1, 0.8, 1) when grounded, (1, 1.2, 1) in air

# @CONFIG: Game-specific bounce boost values - tunable for gameplay feel
# TODO: Move these to BounceConfig resource (see docs/TODO_bounce_configuration.md)
const BOUNCE_FORWARD_BOOST := 5.0  # Forward momentum when W held during bounce
const BOUNCE_UPWARD_BOOST := 3.0   # Upward momentum when W held during bounce
const JUMP_BOOST_MULTIPLIER := 3.5  # Multiplier when spacebar pressed at right time
const JUMP_TIMING_WINDOW := 0.4     # Time window (+/- seconds) for perfect jump timing
const CLIMB_ASSIST_MULTIPLIER := 1.1  # 10% acceleration boost when climbing towards center
const CLIMB_ASSIST_RANGE := 3.0  # Distance to check for climbable objects

# Game-specific state tracking for active bounce system
var _last_grounded_time: float = 0.0
var _was_grounded: bool = false
var _jump_pressed_time: float = -999.0  # Track when jump was pressed
var _can_late_jump: bool = false  # Allow late jump after landing

const SLOPE_MIN_ANGLE := 3.0
const CLIMB_TOLERANCE := 1.0
const WALL_ANGLE := 80.0
const CLIMB_BOOST_RAMP_IN := 0.25
const CLIMB_BOOST_FADE := 1.5
const RIM_SHADER := preload("res://shaders/rim_fresnel.gdshader")

var _support_normal: Vector3 = Vector3.ZERO
var _active_zones: Array[ForceZone] = []
var _zone_speed_cap_scale: float = 1.0
var _climb_bonus: float = 0.0
var _climb_bonus_total: float = 0.0
var _climb_bonus_left: float = 0.0
var _rim_flash: float = 0.0
var _rim_phase: float = 0.0
var _rim_material: ShaderMaterial

var _boost_speed: float = 0.0
var _boost_duration: float = 0.0
var _boost_time_left: float = 0.0

# Game-specific visual feedback nodes
@onready var bounce_particles: GPUParticles3D = $BounceParticles
@onready var perfect_jump_particles: GPUParticles3D = $PerfectJumpParticles
@onready var feedback_label: WorldLabel = $FeedbackLabel
@onready var _body_mesh: MeshInstance3D = $MeshInstance3D


func _ready() -> void:
	if physics_material_override:
		physics_material_override = physics_material_override.duplicate()
	super._ready()
	_setup_rim()


func _physics_process(delta: float) -> void:
	_boost_time_left = maxf(_boost_time_left - delta, 0.0)
	_climb_bonus_left = maxf(_climb_bonus_left - delta, 0.0)
	_apply_zones(delta)
	super._physics_process(delta)  # Call toolkit base implementation
	_apply_slope_rules()
	_handle_active_bounce(delta)  # Game-specific active bounce system
	_handle_climb_assist(delta)  # Assist player climbing steep obstacles


# @UX @VFX @SOUND: Active bounce feedback system
func _handle_active_bounce(delta: float) -> void:
	var current_time := Time.get_ticks_msec() / 1000.0
	
	var jump_pressed := InputManager.consume_jump_press()
	if jump_pressed:
		_jump_pressed_time = current_time
	
	# Track when we hit the ground
	if is_grounded and not _was_grounded:
		_last_grounded_time = current_time
		var time_since_last_bounce := current_time - _last_bounce_time
		
		
		# Only allow active bounce if we recently bounced from something (trampoline, etc.)
		if time_since_last_bounce < 3.0 and _last_bounce_time > 0.0:
			# Enable late jump window
			_can_late_jump = true
			
			# Check if jump was pressed early (before landing)
			var time_since_jump_press := current_time - _jump_pressed_time
			var was_early_jump := time_since_jump_press <= JUMP_TIMING_WINDOW
			
			if was_early_jump or InputManager.get_movement_input().z < -0.1:
				_apply_active_bounce(was_early_jump)
	
	# Handle late jump (pressed after landing, within window)
	elif is_grounded and _can_late_jump:
		if jump_pressed:
			var time_since_landing := current_time - _last_grounded_time
			if time_since_landing <= JUMP_TIMING_WINDOW:
				_apply_active_bounce(true)
				_can_late_jump = false  # Consume the jump
			elif time_since_landing > JUMP_TIMING_WINDOW:
				_can_late_jump = false  # Window expired
	
	_was_grounded = is_grounded


# @CONFIG: Apply active bounce with consistent vertical impulse
func _apply_active_bounce(is_perfect_timing: bool) -> void:
	var boost_multiplier := 1.4
	
	if is_perfect_timing:
		boost_multiplier += JUMP_BOOST_MULTIPLIER
		_show_perfect_jump_feedback()
		var current_time := Time.get_ticks_msec() / 1000.0
		var time_since_last_bounce := current_time - _last_bounce_time
	
	# Add forward momentum in camera direction
	var frame := gravity_frame()
	var forward_dir := frame.horizontal(_camera_basis * Vector3.FORWARD).normalized()
	
	var forward_boost := forward_dir * BOUNCE_FORWARD_BOOST * boost_multiplier
	# Normalized vertical impulse - same height regardless of timing
	var upward_boost := frame.up() * BOUNCE_UPWARD_BOOST * boost_multiplier
	
	apply_central_impulse(forward_boost + upward_boost)
	_show_bounce_feedback()


# @VFX @TODO: Add configurable particle colors and intensity
func _show_bounce_feedback() -> void:
	if bounce_particles:
		bounce_particles.emitting = true
	# @SOUND: Play active bounce sound effect


# @VFX @UX: Perfect jump celebration effects
func _show_perfect_jump_feedback() -> void:
	if perfect_jump_particles:
		perfect_jump_particles.emitting = true
	
	if feedback_label:
		# Show "Nice!" text that bounces left or right
		feedback_label.text = "Nice!"
		feedback_label.visible = true
		feedback_label.apply_roles()
		
		# Random left or right direction
		var direction := 1.0 if randf() > 0.5 else -1.0
		var target_x := direction * 2.0  # Bounce 2 units left or right
		
		var tween := create_tween()
		tween.set_parallel(true)
		# Bounce out to the side and up
		tween.tween_property(feedback_label, "position:x", target_x, 1.0).from(0.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(feedback_label, "position:y", 3.5, 1.0).from(2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		# Fade out text color
		tween.tween_property(feedback_label, "modulate:a", 0.0, 1.0).from(1.0).set_delay(0.3)
		# Fade out outline
		tween.tween_property(feedback_label, "outline_modulate:a", 0.0, 1.0).from(1.0).set_delay(0.3)
		# Reset position after animation
		tween.chain().tween_callback(func(): feedback_label.position = Vector3.ZERO)
	# @SOUND: Play perfect jump celebration sound


# @UX: Climb assist - help player navigate 3D obstacles
func _handle_climb_assist(delta: float) -> void:
	# Only assist when moving and not in air
	if not is_grounded or linear_velocity.length() < 1.0:
		return
	
	# Check for climbable obstacles nearby
	var space_state := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = CLIMB_ASSIST_RANGE
	query.shape = sphere
	query.transform = global_transform
	query.collision_mask = 7  # Check ground, ball, obstacles layers
	query.exclude = [self]
	
	var results := space_state.intersect_shape(query, 10)
	if results.is_empty():
		return
	
	# Find closest climbable obstacle
	var closest_obstacle: Node3D = null
	var closest_dist := INF
	
	for result in results:
		var collider := result.collider as Node3D
		if not collider:
			continue
		
		# Check if it's a climbable obstacle (trampoline, volcano, etc.)
		if collider.is_in_group("bounce_surface") or collider.is_in_group("ramp"):
			var dist := global_position.distance_to(collider.global_position)
			if dist < closest_dist:
				closest_dist = dist
				closest_obstacle = collider
	
	if not closest_obstacle:
		return
	
	# Calculate center point (X, Z only - ignore Y)
	var frame := gravity_frame()
	var target_center := global_position + frame.horizontal(closest_obstacle.global_position - global_position)
	
	# Special case: ramp uses top position instead of center
	if closest_obstacle.is_in_group("ramp"):
		# Offset forward to the "top" of the ramp
		target_center += frame.orientation() * Vector3(0, 1, 2)  # Adjust based on ramp geometry
	
	# Check if player is moving towards the center
	var to_center := (target_center - global_position).normalized()
	var movement_dir := frame.horizontal(linear_velocity).normalized()
	var dot := movement_dir.dot(to_center)
	
	# If moving towards center (dot > 0.5), apply climb assist
	if dot > 0.5:
		var assist_force := movement_dir * 2.0  # Small boost towards center
		apply_central_force(assist_force)


## Impulse that may exceed the scheme's max speed; the allowed ceiling decays back to max_speed over `hold_seconds`.
func apply_speed_boost(direction: Vector3, impulse: float, hold_seconds: float) -> void:
	var velocity_change := direction.normalized() * impulse / mass
	apply_central_impulse(direction.normalized() * impulse)
	var boosted := linear_velocity + velocity_change
	_boost_speed = gravity_frame().horizontal(boosted).length()
	_boost_duration = maxf(hold_seconds, 0.001)
	_boost_time_left = _boost_duration


func _clamp_speed() -> void:
	var max_speed := InputManager.current_scheme.max_speed * _zone_speed_cap_scale
	var ceiling := max_speed
	if _boost_time_left > 0.0 and _boost_speed > max_speed:
		ceiling = lerpf(max_speed, _boost_speed, _boost_time_left / _boost_duration)
	var horizontal := gravity_frame().horizontal(linear_velocity)
	if horizontal.length() > ceiling:
		_set_horizontal_velocity(horizontal.normalized() * ceiling)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var up := gravity_frame().up()
	var best := Vector3.ZERO
	var best_alignment := -INF
	for i in state.get_contact_count():
		var normal := state.get_contact_local_normal(i)
		if normal.dot(state.transform.origin - state.get_contact_collider_position(i)) < 0.0:
			normal = -normal
		var alignment := normal.dot(up)
		if alignment > best_alignment:
			best = normal
			best_alignment = alignment
	_support_normal = best if best_alignment > cos(deg_to_rad(WALL_ANGLE)) else Vector3.ZERO


## Current steepest climbable slope: the scheme's max_climb_angle plus any active climb boost.
func effective_climb_angle() -> float:
	return InputManager.current_scheme.max_climb_angle + _climb_bonus_envelope()


## Temporarily raises the climb limit by `bonus_degrees`; the bonus eases in, then eases out over the final seconds.
func apply_climb_boost(bonus_degrees: float, seconds: float, color: Color = Color(0.3, 0.9, 1.0)) -> void:
	_climb_bonus = bonus_degrees
	_climb_bonus_total = maxf(seconds, CLIMB_BOOST_FADE)
	_climb_bonus_left = _climb_bonus_total
	_rim_flash = 1.0
	if _rim_material:
		_rim_material.set_shader_parameter("rim_color", color)


func is_climb_boost_active() -> bool:
	return _climb_bonus_left > 0.0


func _climb_bonus_envelope() -> float:
	if _climb_bonus_left <= 0.0:
		return 0.0
	var elapsed := _climb_bonus_total - _climb_bonus_left
	var ramp_in := clampf(elapsed / CLIMB_BOOST_RAMP_IN, 0.0, 1.0)
	var fade_out := clampf(_climb_bonus_left / CLIMB_BOOST_FADE, 0.0, 1.0)
	return _climb_bonus * minf(ramp_in, fade_out)


func _apply_slope_rules() -> void:
	var slope := _support_slope()
	if slope.is_empty():
		return
	if slope.angle <= effective_climb_angle() + CLIMB_TOLERANCE:
		_apply_climb_traction(slope.uphill, slope.angle)


## Slope under the ball as {angle, uphill}, or empty when airborne or on (nearly) flat ground.
func _support_slope() -> Dictionary:
	if _support_normal == Vector3.ZERO:
		return {}
	var frame := gravity_frame()
	var angle := frame.slope_angle_degrees(_support_normal)
	if angle < SLOPE_MIN_ANGLE:
		return {}
	return {"angle": angle, "uphill": frame.uphill(_support_normal)}


## Past the climb limit the ball cannot generate uphill speed: the uphill part of the drive is removed, but speed it
## already carries is spent by gravity as usual.
func _filter_drive_input(world_input: Vector3) -> Vector3:
	var slope := _support_slope()
	if slope.is_empty() or slope.angle <= effective_climb_angle() + CLIMB_TOLERANCE:
		return world_input
	var flat_uphill := gravity_frame().horizontal(slope.uphill).normalized()
	var uphill_part := maxf(world_input.dot(flat_uphill), 0.0)
	return world_input - flat_uphill * uphill_part


## Offsets the downhill pull of gravity while the player pushes uphill, so any slope within the limit is climbable.
func _apply_climb_traction(uphill: Vector3, slope_angle: float) -> void:
	var drive := _input_drive_direction()
	var frame := gravity_frame()
	var flat_uphill := frame.horizontal(uphill).normalized()
	var pushing_uphill := drive.dot(flat_uphill)
	if pushing_uphill <= 0.1:
		return
	var gravity := frame.magnitude * InputManager.current_scheme.gravity_scale
	apply_central_force(uphill * gravity * mass * sin(deg_to_rad(slope_angle)) * minf(pushing_uphill, 1.0))


func _input_drive_direction() -> Vector3:
	var input := InputManager.get_movement_input()
	if input.length_squared() < 0.01:
		return Vector3.ZERO
	if InputManager.current_scheme.control_mode == 3:
		return tank_forward() * clampf(-input.z, -1.0, 1.0)
	return camera_relative_input(input)


func _setup_rim() -> void:
	_rim_material = ShaderMaterial.new()
	_rim_material.shader = RIM_SHADER
	_rim_material.set_shader_parameter("intensity", 0.0)
	if _body_mesh:
		_body_mesh.material_overlay = _rim_material


func _process(delta: float) -> void:
	if not _rim_material:
		return
	var strength := 0.0
	if _climb_bonus > 0.0:
		strength = _climb_bonus_envelope() / _climb_bonus
	var fading := _climb_bonus_left > 0.0 and _climb_bonus_left < CLIMB_BOOST_FADE
	var pulse_rate := 2.0
	if fading:
		pulse_rate += 8.0 * (1.0 - _climb_bonus_left / CLIMB_BOOST_FADE)
	_rim_phase += delta * pulse_rate * TAU
	_rim_flash = move_toward(_rim_flash, 0.0, delta * 2.5)
	var pulse := 0.7 + 0.3 * sin(_rim_phase)
	_rim_material.set_shader_parameter("intensity", strength * pulse * 1.6 + _rim_flash * 2.0)


func enter_zone(zone: ForceZone) -> void:
	if not _active_zones.has(zone):
		_active_zones.append(zone)


func exit_zone(zone: ForceZone) -> void:
	_active_zones.erase(zone)


func _apply_zones(delta: float) -> void:
	var grip_scale := 1.0
	var cap_scale := 1.0
	for zone in _active_zones.duplicate():
		if not is_instance_valid(zone):
			_active_zones.erase(zone)
			continue
		grip_scale *= zone.grip
		cap_scale = minf(cap_scale, zone.speed_cap_scale)
		zone.apply_forces(self, delta)
	grip = grip_scale
	_zone_speed_cap_scale = cap_scale
	if not _active_zones.is_empty():
		keep_awake()
