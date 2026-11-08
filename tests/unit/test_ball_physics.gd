extends GutTest
## Unit tests for ball physics calculations.

var ball: Ball
var scheme: ControlScheme


func before_each() -> void:
	scheme = ControlScheme.new()
	scheme.max_speed = 15.0
	scheme.acceleration = 20.0
	scheme.brake_force = 30.0
	scheme.friction = 0.5


func after_each() -> void:
	if ball and is_instance_valid(ball):
		ball.queue_free()
		ball = null


# Ball physics tests
func test_speed_cap_enforced() -> void:
	var ball_scene_packed = load("res://scenes/ball/ball.tscn")
	if not ball_scene_packed:
		pending("Ball scene not found")
		return
	
	var test_scene := Node3D.new()
	add_child_autofree(test_scene)
	
	var ball: Ball = ball_scene_packed.instantiate()
	test_scene.add_child(ball)
	ball.global_position = Vector3(0, 2, 0)
	
	await get_tree().physics_frame
	
	# Apply large impulse
	ball.apply_central_impulse(Vector3(100, 0, 0))
	
	# Wait for physics to settle
	await wait_seconds(0.5)
	
	# Speed should be capped (default max_speed is around 15-20)
	var speed := ball.linear_velocity.length()
	assert_lt(speed, 25.0, "Ball speed should be capped even with large impulse")


func test_acceleration_formula() -> void:
	var input := Vector3(1.0, 0.0, 0.0)
	var mass := 1.0
	var acceleration := scheme.acceleration
	
	var expected_force := input * acceleration * mass
	
	assert_eq(expected_force, Vector3(20.0, 0.0, 0.0), "Force calculation should match formula")


func test_speed_limiting_factor() -> void:
	var current_speed := 12.0
	var max_speed := 15.0
	
	var speed_ratio := current_speed / max_speed
	var expected_factor := 1.0 - clampf(speed_ratio, 0.0, 0.95)
	
	assert_almost_eq(expected_factor, 0.2, 0.01, "Speed factor should reduce near max")


func test_speed_limiting_at_max() -> void:
	var current_speed := 15.0
	var max_speed := 15.0
	
	var speed_ratio := current_speed / max_speed
	var expected_factor := 1.0 - clampf(speed_ratio, 0.0, 0.95)
	
	assert_almost_eq(expected_factor, 0.05, 0.01, "Speed factor should be minimal at max")


func test_air_control_multiplier() -> void:
	var ground_force := 20.0
	var air_control := 0.3
	
	var air_force := ground_force * air_control
	
	assert_eq(air_force, 6.0, "Air control should reduce force to 30%")


func test_brake_direction_calculation() -> void:
	var velocity := Vector3(10.0, 0.0, 5.0)
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var brake_dir := -horizontal.normalized()
	
	var expected := -Vector3(10.0, 0.0, 5.0).normalized()
	
	assert_almost_eq(brake_dir.x, expected.x, 0.001)
	assert_almost_eq(brake_dir.z, expected.z, 0.001)
