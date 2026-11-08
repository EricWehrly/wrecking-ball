extends GutTest
## The rig: one real Camera3D with a PhantomCameraHost, every other shot a PhantomCamera3D on it,
## and the inside-the-ball build-menu shot blending to and from the orbit shot.

const RIG_SCENE := "res://scenes/camera/player_camera_rig.tscn"
const BALL_SCENE := "res://scenes/ball/ball.tscn"
const GROUND_SCENE := "res://scenes/environment/ground.tscn"
const MAIN_SCENE := "res://main.tscn"

var _world: Node3D


func before_each() -> void:
	Gravity.reset()
	_world = Node3D.new()
	add_child_autofree(_world)


func after_each() -> void:
	BogInput.set_build_menu_open(false)
	InterfaceStack.reset()
	Gravity.reset()


func _physics(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame


func _rig_with_ball() -> Dictionary:
	_world.add_child(load(GROUND_SCENE).instantiate())
	var ball: Ball = load(BALL_SCENE).instantiate()
	_world.add_child(ball)
	ball.global_position = Vector3(0, 0.6, 0)
	var rig: PlayerCameraRig = load(RIG_SCENE).instantiate()
	_world.add_child(rig)
	rig.orbit.drive_from_game_input = false
	rig.set_target(ball)
	return {"ball": ball, "rig": rig}


func test_the_rig_has_one_camera_with_a_host_and_pcam_shots() -> void:
	var rig: PlayerCameraRig = load(RIG_SCENE).instantiate()
	_world.add_child(rig)
	assert_eq(rig.find_children("*", "Camera3D", true, false).size(), 1, "exactly one real camera")
	assert_eq(rig.find_children("*", "PhantomCameraHost", true, false).size(), 1)
	assert_eq(rig.host.get_parent(), rig.camera, "the host rides on the camera")
	assert_eq(rig.find_children("*", "PhantomCamera3D", true, false).size(), 2)
	assert_gt(rig.build_menu_shot.priority, rig.orbit_shot.priority, "the menu shot outranks the orbit when shown")


func test_the_main_scene_has_exactly_one_camera_and_no_legacy_orbit_camera() -> void:
	var main: Node = load(MAIN_SCENE).instantiate()
	_world.add_child(main)
	await _physics(2)
	assert_eq(main.find_children("*", "Camera3D", true, false).size(), 1)
	assert_eq(main.find_children("*", "PhantomCameraHost", true, false).size(), 1)
	assert_eq(main.find_children("*", "OrbitCamera", true, false).size(), 0)
	assert_not_null(main.get_node("CameraRig") as PlayerCameraRig)


func test_the_host_makes_the_orbit_shot_live_and_the_camera_follows_it() -> void:
	var s := _rig_with_ball()
	var rig: PlayerCameraRig = s.rig
	await _physics(10)
	assert_eq(rig.active_shot(), rig.orbit_shot)
	assert_lt(rig.camera.global_position.distance_to(rig.orbit_shot.global_position), 0.5, "the real camera sits on the live pcam")


func test_the_build_menu_shot_blends_to_the_inside_of_the_ball_and_back() -> void:
	var s := _rig_with_ball()
	var rig: PlayerCameraRig = s.rig
	var ball: Ball = s.ball
	await _physics(10)
	var orbit_distance := rig.camera.global_position.distance_to(ball.global_position)
	assert_gt(orbit_distance, 5.0)

	BogInput.set_build_menu_open(true)
	await _physics(3)
	assert_eq(rig.active_shot(), rig.build_menu_shot, "the host hands the camera to the menu shot at once")
	assert_gt(rig.camera.global_position.distance_to(ball.global_position), 1.0, "but the camera has not arrived: it is blending")
	await _physics(60)
	assert_lt(rig.camera.global_position.distance_to(ball.global_position), 0.2, "the camera ends inside the ball")
	assert_eq(rig.build_menu_shot.tween_duration, 0.0, "the lent tween is taken back")

	BogInput.set_build_menu_open(false)
	await _physics(3)
	assert_eq(rig.active_shot(), rig.orbit_shot)
	await _physics(60)
	assert_almost_eq(rig.camera.global_position.distance_to(ball.global_position), orbit_distance, 0.5, "back at the orbit")
	assert_eq(rig.orbit_shot.tween_duration, 0.0)


func test_the_menu_shot_looks_the_way_the_orbit_looked() -> void:
	var s := _rig_with_ball()
	var rig: PlayerCameraRig = s.rig
	rig.orbit.yaw = deg_to_rad(40)
	await _physics(10)
	var orbit_forward := -rig.orbit_shot.global_basis.z
	orbit_forward.y = 0.0
	var menu_forward := -rig.build_menu_shot.global_basis.z
	menu_forward.y = 0.0
	assert_gt(orbit_forward.normalized().dot(menu_forward.normalized()), 0.99)


func test_the_menu_shot_stays_level_while_the_ball_spins() -> void:
	var s := _rig_with_ball()
	var rig: PlayerCameraRig = s.rig
	var ball: Ball = s.ball
	await _physics(5)
	ball.angular_velocity = Vector3(10, 3, 0)
	await _physics(30)
	assert_gt(rig.build_menu_shot.global_basis.y.dot(Vector3.UP), 0.999, "the shot takes the ball's position, not its rotation")
	assert_lt(rig.build_menu_shot.global_position.distance_to(ball.global_position), 0.1)
