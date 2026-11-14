class_name OrbitShotDriver
extends Node
## Drives one PhantomCamera3D (follow and look-at off) as a user-controlled orbit around a target,
## in the target's gravity frame: the orbit stays above the target along the frame's up and never
## rolls, however gravity turns. The camera math is the toolkit `OrbitCamera`'s (constant distance,
## yaw does not change height, pitch does not change yaw), moved onto a pcam so a
## `PhantomCameraHost` can blend to and from other shots.
##
## The shot is written in `_physics_process`: with physics interpolation on, the host runs its
## camera logic on physics ticks and interpolates the one real Camera3D between them. Look input
## is accumulated every rendered frame (`_process`) and only turns the angles, so no mouse motion
## is lost on frames without a physics tick.
##
## Game-agnostic by intent: the target supplies `gravity_frame()` (optional), `focus_offset`
## (optional, a Vector3 the orbit centre is shifted by) and
## `set_camera_basis(basis)` (optional); input arrives through `apply_input()`.

@export var shot: PhantomCamera3D
@export_group("Orbit")
@export var follow_distance := 10.0
@export var orbit_height := 2.0
## How fast the orbit centre catches up with the target (per second).
@export var follow_speed := 8.0
@export_group("Pitch")
@export var default_pitch_degrees := 20.0
@export var min_pitch_degrees := 5.0
@export var max_pitch_degrees := 80.0
@export_group("Input")
@export var yaw_rate_degrees := 120.0
@export var pitch_rate_degrees := 90.0
@export var mouse_degrees_per_pixel := 0.3
## When true the mouse only turns the camera while the cursor is captured.
@export var mouse_look_needs_capture := true
## Orbit about the target's gravity up instead of world +Y.
@export var follow_target_gravity := true
@export var drive_from_game_input := true

var target: Node3D
var view_frame := GravityFrame.new()
## Radians. 0 = behind the target along the view basis' +Z.
var yaw := 0.0
## Radians above the horizontal.
var pitch := 0.0

var _view_basis := FrameBasisTracker.new()
var _smooth_center := Vector3.ZERO


func _ready() -> void:
	pitch = deg_to_rad(default_pitch_degrees)


func _process(delta: float) -> void:
	if drive_from_game_input and target != null:
		apply_input(GameplayInputScheme.look_mouse(), GameplayInputScheme.look_rate(), delta)


func _physics_process(delta: float) -> void:
	step(delta)


func set_target(new_target: Node3D) -> void:
	target = new_target
	snap_to_target()


## Puts the smoothed centre on the target now, so the next pose is already framed.
func snap_to_target() -> void:
	if target == null:
		return
	_adopt_target_frame()
	_view_basis.snap_to(view_frame)
	_smooth_center = _focus_point() + view_frame.up() * orbit_height


## `mouse` is pixels moved this frame; `rate` is stick (or key) deflection, y positive = look down.
func apply_input(mouse: Vector2, rate: Vector2, delta: float) -> void:
	var yaw_delta := -rate.x * deg_to_rad(yaw_rate_degrees) * delta
	var pitch_delta := rate.y * deg_to_rad(pitch_rate_degrees) * delta
	if not mouse_look_needs_capture or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw_delta -= mouse.x * deg_to_rad(mouse_degrees_per_pixel)
		pitch_delta += mouse.y * deg_to_rad(mouse_degrees_per_pixel)
	rotate_view(yaw_delta, pitch_delta)


func rotate_view(yaw_delta: float, pitch_delta: float) -> void:
	yaw += yaw_delta
	pitch = clampf(pitch + pitch_delta, deg_to_rad(min_pitch_degrees), deg_to_rad(max_pitch_degrees))


## One camera tick: follow the target's frame and centre, pose the shot, hand the target its drive basis.
func step(delta: float) -> void:
	if target == null or shot == null:
		return
	_adopt_target_frame()
	_view_basis.follow(view_frame.up())
	var up := view_frame.up()
	_smooth_center = _smooth_center.lerp(_focus_point() + up * orbit_height, clampf(follow_speed * delta, 0.0, 1.0))
	var position := _smooth_center + camera_offset()
	shot.global_transform = Transform3D(Basis.looking_at(_smooth_center - position, up), position)
	if target.has_method("set_camera_basis"):
		target.set_camera_basis(flat_basis())


## Camera position relative to the orbit centre, in world space.
func camera_offset() -> Vector3:
	var horizontal_radius := follow_distance * cos(pitch)
	var vertical_offset := follow_distance * sin(pitch)
	return _view_basis.basis * Vector3(horizontal_radius * sin(yaw), vertical_offset, horizontal_radius * cos(yaw))


## The drive basis: yaw about the view's up. Forward (-Z) is "away from the camera".
func flat_basis() -> Basis:
	return _view_basis.basis * Basis(Vector3.UP, yaw)


func orbit_center() -> Vector3:
	return _smooth_center


func _focus_point() -> Vector3:
	var offset: Variant = target.get(&"focus_offset")
	return target.global_position + (offset as Vector3 if offset is Vector3 else Vector3.ZERO)


func _adopt_target_frame() -> void:
	if follow_target_gravity and target != null and target.has_method("gravity_frame"):
		view_frame = target.gravity_frame()
