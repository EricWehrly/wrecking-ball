extends GutTest
## The rig: one real Camera3D with a PhantomCameraHost, every other shot a PhantomCamera3D on it.

const RIG_SCENE := "res://scenes/camera/player_camera_rig.tscn"
const GROUND_SCENE := "res://scenes/environment/ground.tscn"
const MAIN_SCENE := "res://scenes/levels/raft_sandbox.tscn"

var _world: Node3D


func before_each() -> void:
	Gravity.reset()
	_world = Node3D.new()
	add_child_autofree(_world)


func after_each() -> void:
	InterfaceStack.reset()
	Gravity.reset()


func _physics(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame


func _rig_with_target() -> Dictionary:
	_world.add_child(load(GROUND_SCENE).instantiate())
	var body := Node3D.new()
	_world.add_child(body)
	body.global_position = Vector3(0, 0.6, 0)
	var rig: PlayerCameraRig = load(RIG_SCENE).instantiate()
	_world.add_child(rig)
	rig.orbit.drive_from_game_input = false
	rig.set_target(body)
	return {"body": body, "rig": rig}


func test_the_rig_has_one_camera_with_a_host_and_pcam_shots() -> void:
	var rig: PlayerCameraRig = load(RIG_SCENE).instantiate()
	_world.add_child(rig)
	assert_eq(rig.find_children("*", "Camera3D", true, false).size(), 1, "exactly one real camera")
	assert_eq(rig.find_children("*", "PhantomCameraHost", true, false).size(), 1)
	assert_eq(rig.host.get_parent(), rig.camera, "the host rides on the camera")
	assert_eq(rig.find_children("*", "PhantomCamera3D", true, false).size(), 1)


func test_the_main_scene_has_exactly_one_camera_and_no_legacy_orbit_camera() -> void:
	var main: Node = load(MAIN_SCENE).instantiate()
	_world.add_child(main)
	await _physics(2)
	assert_eq(main.find_children("*", "Camera3D", true, false).size(), 1)
	assert_eq(main.find_children("*", "PhantomCameraHost", true, false).size(), 1)
	assert_eq(main.find_children("*", "OrbitCamera", true, false).size(), 0)
	assert_eq(main.find_children("*", "PlayerCameraRig", true, false).size(), 1)


func test_the_host_makes_the_orbit_shot_live_and_the_camera_follows_it() -> void:
	var s := _rig_with_target()
	var rig: PlayerCameraRig = s.rig
	await _physics(10)
	assert_eq(rig.active_shot(), rig.orbit_shot)
	assert_lt(rig.camera.global_position.distance_to(rig.orbit_shot.global_position), 0.5, "the real camera sits on the live pcam")
