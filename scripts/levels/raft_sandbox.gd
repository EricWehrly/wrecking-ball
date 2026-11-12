extends Node3D
## The raft sandbox: the chain-link raft in the arena, the player walking its shell (WASD,
## camera-relative; Q/E turn the camera) and the wrecking ball on the mouse hand (move the mouse
## to move the hand; left click spins, left click again launches; Space jumps). Pad: left stick
## walks (analogue), right stick places the hand, RT swings, A jumps, LB/RB turn the camera.
## `-- --swing-demo` replaces the input with the scripted review clip (`SwingDemo`).

const CAMERA_RIG_SCENE := preload("res://scenes/camera/player_camera_rig.tscn")
const ARENA_SCENE_PATH := "res://scenes/environment/drowned_colosseum.tscn"
const DEMO_ARG := "--swing-demo"
const RAFT_RADIUS := 6.0

var raft: RaftFrame
var links: RaftLinks
var walker: RaftWalker
var rig: WreckingRig
var camera_rig: PlayerCameraRig

var _demo_mode := false


func _ready() -> void:
	_demo_mode = DEMO_ARG in OS.get_cmdline_user_args()
	_add_environment()
	raft = RaftFrame.new()
	raft.name = "Raft"
	raft.radius = RAFT_RADIUS
	add_child(raft)
	links = RaftLinks.new()
	links.name = "Links"
	raft.add_child(links)
	links.build(RAFT_RADIUS)

	walker = RaftWalker.new()
	walker.name = "Player"
	walker.locks_heels = true
	add_child(walker)
	walker.place_on(raft, Vector3.UP, Vector3.FORWARD)

	rig = WreckingRig.new()
	rig.name = "WreckingRig"
	add_child(rig)
	rig.attach(walker)
	if not PlayerCharacter.attach(walker, rig):
		walker.add_child(PlayerFigure.build())

	var strikes := RaftStrikes.new()
	strikes.name = "RaftStrikes"
	add_child(strikes)
	strikes.watch(rig, raft, links)

	camera_rig = CAMERA_RIG_SCENE.instantiate() as PlayerCameraRig
	camera_rig.capture_mouse_on_ready = not _demo_mode
	add_child(camera_rig)
	camera_rig.orbit.mouse_degrees_per_pixel = 0.0
	camera_rig.orbit.follow_distance = 9.0
	camera_rig.orbit.orbit_height = 2.2
	camera_rig.orbit.pitch = deg_to_rad(24.0)
	if _demo_mode:
		camera_rig.orbit.yaw = deg_to_rad(50.0)
	camera_rig.set_target(walker)

	if _demo_mode:
		var demo := SwingDemo.new()
		demo.name = "SwingDemo"
		add_child(demo)
		demo.drive(rig)
	else:
		SwingInputScheme.enable()
		SwingInputScheme.swing_action.just_triggered.connect(_on_swing_pressed)


func _exit_tree() -> void:
	if not _demo_mode and SwingInputScheme.swing_action != null:
		if SwingInputScheme.swing_action.just_triggered.is_connected(_on_swing_pressed):
			SwingInputScheme.swing_action.just_triggered.disconnect(_on_swing_pressed)
		SwingInputScheme.disable()


func _physics_process(delta: float) -> void:
	if _demo_mode:
		return
	if InputManager.consume_jump_press():
		walker.jump()
	walker.walk(GameplayInputScheme.movement(), delta)
	rig.steer_hand(SwingInputScheme.hand_stick(), delta)


func _process(_delta: float) -> void:
	if not _demo_mode:
		rig.move_hand(SwingInputScheme.hand_motion())


func _on_swing_pressed() -> void:
	rig.press_swing()


func _add_environment() -> void:
	if ResourceLoader.exists(ARENA_SCENE_PATH):
		var arena := (load(ARENA_SCENE_PATH) as PackedScene).instantiate()
		arena.name = "Arena"
		add_child(arena)
		return
	add_child(FallbackArena.build())
