class_name RaftSandbox
extends Node3D
## The raft sandbox: the chain-link raft in the arena, the player walking its shell (WASD,
## camera-relative; Q/E turn the camera) and the wrecking ball on the mouse hand (move the mouse to
## move the hand). Swing (docs/SWING_CONTROLS.md): hold left click to spin the ball up, tap right
## click to lock the speed, hold right click past 1.5 s to brake, left click again once locked to
## launch, the wheel pays the chain out and in. Space jumps, Shift dodges toward the walk direction,
## Ctrl toggles footwork. Pad: left stick walks, right stick X turns the camera, RT accelerate, LT
## lock / brake, RB / LB extend / retract the chain, A jumps, B dodges, left stick click toggles
## footwork.
## `-- --swing-demo` replaces the input with the scripted review clip (`SwingDemo`).
## The wave machine in the outer wall goes off on the 9 dev key, or at `-- --wave-at=<seconds>`.
##
## An empty arena to practise in: its `bout` stands down, so nothing is won or lost (a run, `ArenaRun`,
## starts it per room). The water throws you back up, enemies who go in just sink. 1-5 spawn a set of fighters (`SPAWN_SETS`) round your ball in
## place of whoever is there, Alt+number larger ones (`EnemyArchetype.enlarged`; Shift and Ctrl are
## dodge and footwork), 6 clears the water.
## Tests and review clips start with fighters through `-- --enemies=thug,shieldman`.

const CAMERA_RIG_SCENE := preload("res://scenes/camera/player_camera_rig.tscn")
const HUD_SCENE := preload("res://scenes/ui/hud.tscn")
const PAUSE_MENU_SCENE := preload("res://scenes/ui/pause_menu.tscn")
const SETTINGS_PANEL_SCENE := preload("res://scenes/ui/settings_panel.tscn")
const ARENA_SCENE_PATH := "res://scenes/environment/drowned_colosseum.tscn"
const DEMO_ARG := "--swing-demo"
const ENEMIES_ARG := "--enemies="
## Enemies ride armed (spiked) balls; later the difficulty director decides this.
const ARMED_ARG := "--armed-balls"
const SPAWN_SETS: Array[Array] = [
	[&"thug"],
	[&"shieldman"],
	[&"spearman", &"brute"],
	[&"netter", &"veles", &"laquearius"],
	[&"thug", &"shieldman", &"scissor", &"basher"],
]
const SPAWN_KEYS: Array[StringName] = [&"spawn_1", &"spawn_2", &"spawn_3", &"spawn_4", &"spawn_5"]
const CRATE_COUNT := 2
## The wave machine's place on the outer wall (angle round the arena), off to the side of the fight.
const WAVE_MACHINE_THETA := PI
## The hero's reach for raft sizing: the spin's radius plus her arm. Her raft is sized from it as an enemy's is.
const HERO_REACH := 2.85
const RAFT_RADIUS := HERO_REACH * EnemyArchetype.RAFT_RADIUS_OF_REACH

var raft: RaftFrame
var links: RaftLinks
var walker: RaftWalker
var rig: WreckingRig
var camera_rig: PlayerCameraRig
var bout: Bout
var swing_controls := SwingControls.new()
var enemies: Array[RaftEnemy] = []
var arena: Node3D
var hud: Hud

var _demo_mode := false
var _squad: Node3D
var _dodge_pending := false
var wave_machine: WaveMachine
var _wave_at := -1.0
var _elapsed := 0.0

## Tests set this to run the scene as if launched with these user args.
static var args_override := PackedStringArray()


static func user_args() -> PackedStringArray:
	return args_override if not args_override.is_empty() else OS.get_cmdline_user_args()


func _ready() -> void:
	_demo_mode = DEMO_ARG in user_args()
	_add_environment()
	raft = RaftFrame.new()
	raft.name = "Raft"
	raft.radius = RAFT_RADIUS
	add_child(raft)
	raft.float_at(Vector3.ZERO)
	links = RaftLinks.new()
	links.name = "Links"
	raft.add_child(links)
	links.build(RAFT_RADIUS)

	walker = RaftWalker.new()
	walker.name = "Player"
	walker.locks_heels = true
	walker.reports_wounds = true
	walker.home_raft = raft
	add_child(walker)
	walker.place_on(raft, Vector3.UP, Vector3.FORWARD)

	rig = WreckingRig.new()
	rig.name = "WreckingRig"
	add_child(rig)
	rig.attach(walker)
	walker.guard = HeroGuard.new(rig, walker.wounds)
	if not PlayerCharacter.attach(walker, rig):
		walker.add_child(PlayerFigure.build())

	var strikes := RaftStrikes.new()
	strikes.name = "RaftStrikes"
	add_child(strikes)
	strikes.watch(rig, raft, links)

	_squad = _new_squad()
	enemies = EnemyRafts.spawn_ring(_squad, raft, walker, rig, _enemy_ids(), user_args().has(ARMED_ARG))
	_add_crates()
	bout = Bout.new()
	bout.name = "Bout"
	bout.stand_down()
	add_child(bout)
	wave_machine = WaveMachine.new()
	wave_machine.name = "WaveMachine"
	wave_machine.theta = WAVE_MACHINE_THETA
	add_child(wave_machine)
	_wave_at = _arg_float("--wave-at=", -1.0)
	var ball_hits := BallHits.new()
	ball_hits.name = "BallHits"
	add_child(ball_hits)
	ball_hits.watch(rig, walker, raft)
	EventBus.subscribe(NetTangled, _on_net_tangled)
	var slow_motion := BoardedSlowMotion.new()
	slow_motion.name = "BoardedSlowMotion"
	add_child(slow_motion)
	slow_motion.watch(walker)
	var combat_fx := CombatFx.new()
	combat_fx.name = "CombatFx"
	add_child(combat_fx)
	var hud_layer := CanvasLayer.new()
	hud_layer.name = "HudLayer"
	add_child(hud_layer)
	hud = HUD_SCENE.instantiate() as Hud
	hud_layer.add_child(hud)
	_add_menus()

	camera_rig = CAMERA_RIG_SCENE.instantiate() as PlayerCameraRig
	camera_rig.capture_mouse_on_ready = not _demo_mode
	add_child(camera_rig)
	_configure_camera()
	_apply_camera_args()
	camera_rig.set_target(walker)

	if _demo_mode:
		var demo := SwingDemo.new()
		demo.name = "SwingDemo"
		add_child(demo)
		demo.drive(rig)
	else:
		SwingInputScheme.enable()
		SwingInputScheme.chain_extend_action.just_triggered.connect(_on_chain_extend_pressed)
		SwingInputScheme.chain_retract_action.just_triggered.connect(_on_chain_retract_pressed)
		GameplayInputScheme.dodge_action.just_triggered.connect(_on_dodge_pressed)
		GameplayInputScheme.footwork_action.just_triggered.connect(_on_footwork_pressed)
	_after_ready()


## Subclass hook: the scene is built and the camera is set; shape the run from here.
func _after_ready() -> void:
	pass


## Subclass hook: the camera's resting orbit (`camera_rig` exists, the target isn't set yet).
func _configure_camera() -> void:
	camera_rig.orbit.mouse_degrees_per_pixel = 0.0
	camera_rig.orbit.follow_distance = 9.0
	camera_rig.orbit.orbit_height = 2.2
	camera_rig.orbit.pitch = deg_to_rad(24.0)
	if _demo_mode:
		camera_rig.orbit.yaw = deg_to_rad(50.0)


## Subclass hook: build the colosseum's walls a frame at a time after its water.
func _staged_arena() -> bool:
	return false


func _exit_tree() -> void:
	EventBus.unsubscribe(NetTangled, _on_net_tangled)
	if not _demo_mode and SwingInputScheme.chain_extend_action != null:
		if SwingInputScheme.chain_extend_action.just_triggered.is_connected(_on_chain_extend_pressed):
			SwingInputScheme.chain_extend_action.just_triggered.disconnect(_on_chain_extend_pressed)
		if SwingInputScheme.chain_retract_action.just_triggered.is_connected(_on_chain_retract_pressed):
			SwingInputScheme.chain_retract_action.just_triggered.disconnect(_on_chain_retract_pressed)
		if GameplayInputScheme.dodge_action.just_triggered.is_connected(_on_dodge_pressed):
			GameplayInputScheme.dodge_action.just_triggered.disconnect(_on_dodge_pressed)
		if GameplayInputScheme.footwork_action.just_triggered.is_connected(_on_footwork_pressed):
			GameplayInputScheme.footwork_action.just_triggered.disconnect(_on_footwork_pressed)
		SwingInputScheme.disable()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _wave_at >= 0.0 and _elapsed >= _wave_at:
		_wave_at = -1.0
		wave_machine.trigger()
	var hero_delta := BoardedSlowMotion.hero_delta(delta)
	if _demo_mode:
		walker.walk(Vector3.ZERO, hero_delta)
		return
	if InputManager.consume_jump_press():
		walker.jump()
	if _dodge_pending:
		_dodge_pending = false
		walker.dodge_with_intent(GameplayInputScheme.movement())
	walker.walk(GameplayInputScheme.movement(), hero_delta)
	if swing_controls.step(rig.sim, hero_delta, SwingInputScheme.accelerate_held(), SwingInputScheme.lock_held(), _attack_imminent()):
		(walker.guard as HeroGuard).parry()


func _attack_imminent() -> bool:
	for node in get_tree().get_nodes_in_group(RaftEnemy.GROUP):
		if (node as RaftEnemy).is_strike_imminent(walker):
			return true
	return false


func _process(_delta: float) -> void:
	if not _demo_mode:
		rig.move_hand(SwingInputScheme.hand_motion())


func _unhandled_input(event: InputEvent) -> void:
	if DebugKeys.matches(event, DebugKeys.key_for(&"wave")):
		wave_machine.trigger()
	if DebugKeys.matches(event, DebugKeys.key_for(&"spawn_clear")):
		clear_enemies()
		get_viewport().set_input_as_handled()
		return
	for index in SPAWN_KEYS.size():
		if DebugKeys.matches(event, DebugKeys.key_for(SPAWN_KEYS[index])):
			spawn_set(index, (event as InputEventKey).alt_pressed)
			get_viewport().set_input_as_handled()
			return


## Replaces whoever is on the water with set `index` (0-based), larger when `large`.
func spawn_set(index: int, large: bool) -> Array[RaftEnemy]:
	clear_enemies()
	var archetypes: Array[EnemyArchetype] = []
	for id: StringName in SPAWN_SETS[index]:
		var archetype := EnemyArchetypes.by_id(id)
		archetypes.append(archetype.enlarged() if large else archetype)
	enemies = EnemyRafts.spawn_ring_of(_squad, raft, walker, rig, archetypes, user_args().has(ARMED_ARG))
	print("Spawned: %s" % ", ".join(archetypes.map(_archetype_name)))
	return enemies


## Takes every fighter off the water, with their rafts and whatever they've thrown.
func clear_enemies() -> void:
	remove_child(_squad)
	_squad.queue_free()
	_squad = _new_squad()
	enemies = []


func _archetype_name(archetype: EnemyArchetype) -> String:
	return archetype.display_name


## The enemies, their rafts and whatever they throw live under this, so a new set clears them all.
func _new_squad() -> Node3D:
	var squad := Node3D.new()
	squad.name = "Squad"
	add_child(squad)
	return squad


## `--name=<number>` from the user args, or `fallback`.
func _arg_float(prefix: String, fallback: float) -> float:
	for arg in user_args():
		if arg.begins_with(prefix):
			return arg.trim_prefix(prefix).to_float()
	return fallback


func _on_chain_extend_pressed() -> void:
	rig.sim.adjust_spin_radius(SwingControls.CHAIN_STEP_METERS)


func _on_chain_retract_pressed() -> void:
	rig.sim.adjust_spin_radius(-SwingControls.CHAIN_STEP_METERS)


func _on_dodge_pressed() -> void:
	_dodge_pending = true


func _on_footwork_pressed() -> void:
	walker.jog_mode = not walker.jog_mode
	EventBus.emit(FootworkModeChanged.new(walker.jog_mode))


func _add_menus() -> void:
	var menu_layer := CanvasLayer.new()
	menu_layer.name = "MenuLayer"
	menu_layer.layer = 10
	add_child(menu_layer)
	var pause_menu := PAUSE_MENU_SCENE.instantiate()
	var settings_panel := SETTINGS_PANEL_SCENE.instantiate()
	menu_layer.add_child(pause_menu)
	menu_layer.add_child(settings_panel)
	pause_menu.settings_requested.connect(settings_panel.show)


## A neutral bridge laid across the gap toward each of the first two enemies (never a foul to cross).
func _add_crates() -> void:
	for index in mini(enemies.size(), CRATE_COUNT):
		var crate := FloatingCrate.new()
		crate.name = "Crate%d" % index
		add_child(crate)
		var far_raft := enemies[index].home_raft
		crate.float_at((raft.center() + far_raft.center()) * 0.5)
		crate.lay_along(far_raft.center() - raft.center())


## `--camera-pitch=<degrees>` / `--camera-yaw=<degrees>` / `--camera-distance=<m>` for review shots.
func _apply_camera_args() -> void:
	for arg in user_args():
		if arg.begins_with("--camera-distance="):
			camera_rig.orbit.follow_distance = arg.trim_prefix("--camera-distance=").to_float()
		elif arg.begins_with("--camera-pitch="):
			camera_rig.orbit.pitch = deg_to_rad(arg.trim_prefix("--camera-pitch=").to_float())
		elif arg.begins_with("--camera-yaw="):
			camera_rig.orbit.yaw = deg_to_rad(arg.trim_prefix("--camera-yaw=").to_float())


func _enemy_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for arg in user_args():
		if arg.begins_with(ENEMIES_ARG):
			ids.clear()
			for id in arg.trim_prefix(ENEMIES_ARG).split(",", false):
				ids.append(StringName(id))
	return ids


func _on_net_tangled(event: NetTangled) -> void:
	if event.target == walker:
		rig.sim.tangle(event.seconds)


func _add_environment() -> void:
	if ResourceLoader.exists(ARENA_SCENE_PATH):
		arena = (load(ARENA_SCENE_PATH) as PackedScene).instantiate()
		arena.name = "Arena"
		if arena is DrownedColosseum:
			(arena as DrownedColosseum).staged_build = _staged_arena()
		add_child(arena)
		return
	arena = FallbackArena.build()
	add_child(arena)
