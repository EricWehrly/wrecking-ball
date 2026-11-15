class_name RaftSandbox
extends Node3D
## The raft sandbox: the chain-link raft in the arena, the player walking its shell (WASD,
## camera-relative; Q/E turn the camera) and the wrecking ball on the mouse hand (move the mouse
## to move the hand; left click spins, left click again launches; Space jumps). Pad: left stick
## walks (analogue), right stick places the hand, RT swings, A jumps, B dodges, X parries,
## LB/RB turn the camera, left stick click toggles footwork. Keyboard/mouse: Shift dodges toward the walk
## direction, right click parries, Ctrl toggles footwork (roll the ball where you point, or walk across it).
## `-- --swing-demo` replaces the input with the scripted review clip (`SwingDemo`).
## The wave machine in the outer wall goes off on the 9 dev key, or at `-- --wave-at=<seconds>`.
##
## Enemies ring the raft, each on its own raft: `-- --enemies=thug,shieldman` picks them
## (default `DEFAULT_ENEMIES`; the swing demo has none unless asked). A bout that ends restarts
## the scene (room flow comes later).
##
## Practice: 1-5 call a set of fighters (`PRACTICE_SETS`) in place of whoever is fighting, Alt+number
## larger ones (`EnemyArchetype.enlarged`; Shift and Ctrl are dodge and footwork). Once a set has
## been called a finished bout no longer restarts the scene: call the next. `-- --practice` starts
## empty; `-- --practice-set=3` (`=3L` larger) starts with a set in, for review clips.

const CAMERA_RIG_SCENE := preload("res://scenes/camera/player_camera_rig.tscn")
const HUD_SCENE := preload("res://scenes/ui/hud.tscn")
const ARENA_SCENE_PATH := "res://scenes/environment/drowned_colosseum.tscn"
const DEMO_ARG := "--swing-demo"
const ENEMIES_ARG := "--enemies="
## Enemies ride armed (spiked) balls; later the difficulty director decides this.
const ARMED_ARG := "--armed-balls"
const DEFAULT_ENEMIES: Array[StringName] = [&"thug", &"shieldman", &"netter"]
const RESTART_SECONDS := 3.0
const PRACTICE_ARG := "--practice"
const PRACTICE_SET_ARG := "--practice-set="
const PRACTICE_SETS: Array[Array] = [
	[&"thug"],
	[&"shieldman"],
	[&"spearman", &"brute"],
	[&"netter", &"veles", &"laquearius"],
	[&"thug", &"shieldman", &"scissor", &"basher"],
]
const PRACTICE_KEYS: Array[StringName] = [&"practice_1", &"practice_2", &"practice_3", &"practice_4", &"practice_5"]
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
var enemies: Array[RaftEnemy] = []

var _demo_mode := false
## Practising: a set was called (or `--practice`), so a finished bout doesn't restart the scene.
var practising := false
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

	practising = user_args().has(PRACTICE_ARG)
	_squad = _new_squad()
	enemies = EnemyRafts.spawn_ring(_squad, raft, walker, rig, _enemy_ids(), user_args().has(ARMED_ARG))
	_add_crates()
	wave_machine = WaveMachine.new()
	wave_machine.name = "WaveMachine"
	wave_machine.theta = WAVE_MACHINE_THETA
	add_child(wave_machine)
	_wave_at = _arg_float("--wave-at=", -1.0)
	var ball_hits := BallHits.new()
	ball_hits.name = "BallHits"
	add_child(ball_hits)
	ball_hits.watch(rig, walker, raft)
	bout = Bout.new()
	bout.name = "Bout"
	add_child(bout)
	bout.start(walker, enemies)
	EventBus.subscribe(BoutEnded, _on_bout_ended)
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
	hud_layer.add_child(HUD_SCENE.instantiate())

	camera_rig = CAMERA_RIG_SCENE.instantiate() as PlayerCameraRig
	camera_rig.capture_mouse_on_ready = not _demo_mode
	add_child(camera_rig)
	camera_rig.orbit.mouse_degrees_per_pixel = 0.0
	camera_rig.orbit.follow_distance = 9.0
	camera_rig.orbit.orbit_height = 2.2
	camera_rig.orbit.pitch = deg_to_rad(24.0)
	if _demo_mode:
		camera_rig.orbit.yaw = deg_to_rad(50.0)
	_apply_camera_args()
	camera_rig.set_target(walker)

	for arg in user_args():
		if arg.begins_with(PRACTICE_SET_ARG):
			var choice := arg.trim_prefix(PRACTICE_SET_ARG)
			call_practice_set(clampi(choice.to_int() - 1, 0, PRACTICE_SETS.size() - 1), choice.ends_with("L"))
	if _demo_mode:
		var demo := SwingDemo.new()
		demo.name = "SwingDemo"
		add_child(demo)
		demo.drive(rig)
	else:
		SwingInputScheme.enable()
		SwingInputScheme.swing_action.just_triggered.connect(_on_swing_pressed)
		GameplayInputScheme.dodge_action.just_triggered.connect(_on_dodge_pressed)
		GameplayInputScheme.parry_action.just_triggered.connect(_on_parry_pressed)
		GameplayInputScheme.footwork_action.just_triggered.connect(_on_footwork_pressed)


func _exit_tree() -> void:
	EventBus.unsubscribe(BoutEnded, _on_bout_ended)
	EventBus.unsubscribe(NetTangled, _on_net_tangled)
	if not _demo_mode and SwingInputScheme.swing_action != null:
		if SwingInputScheme.swing_action.just_triggered.is_connected(_on_swing_pressed):
			SwingInputScheme.swing_action.just_triggered.disconnect(_on_swing_pressed)
		if GameplayInputScheme.dodge_action.just_triggered.is_connected(_on_dodge_pressed):
			GameplayInputScheme.dodge_action.just_triggered.disconnect(_on_dodge_pressed)
		if GameplayInputScheme.parry_action.just_triggered.is_connected(_on_parry_pressed):
			GameplayInputScheme.parry_action.just_triggered.disconnect(_on_parry_pressed)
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
	rig.steer_hand(SwingInputScheme.hand_stick(), hero_delta)


func _process(_delta: float) -> void:
	if not _demo_mode:
		rig.move_hand(SwingInputScheme.hand_motion())


func _unhandled_input(event: InputEvent) -> void:
	if DebugKeys.matches(event, DebugKeys.key_for(&"wave")):
		wave_machine.trigger()
	for index in PRACTICE_KEYS.size():
		if DebugKeys.matches(event, DebugKeys.key_for(PRACTICE_KEYS[index])):
			call_practice_set(index, (event as InputEventKey).alt_pressed)
			get_viewport().set_input_as_handled()
			return


## Replaces whoever is fighting with practice set `index` (0-based), larger when `large`.
func call_practice_set(index: int, large: bool) -> Array[RaftEnemy]:
	practising = true
	remove_child(_squad)
	_squad.queue_free()
	_squad = _new_squad()
	var archetypes: Array[EnemyArchetype] = []
	for id: StringName in PRACTICE_SETS[index]:
		var archetype := EnemyArchetypes.by_id(id)
		archetypes.append(archetype.enlarged() if large else archetype)
	enemies = EnemyRafts.spawn_ring_of(_squad, raft, walker, rig, archetypes, user_args().has(ARMED_ARG))
	bout.start(walker, enemies)
	print("Practice: %s" % ", ".join(archetypes.map(_archetype_name)))
	return enemies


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


func _on_swing_pressed() -> void:
	rig.press_swing()


func _on_dodge_pressed() -> void:
	_dodge_pending = true


func _on_parry_pressed() -> void:
	(walker.guard as HeroGuard).parry()


func _on_footwork_pressed() -> void:
	walker.jog_mode = not walker.jog_mode
	EventBus.emit(FootworkModeChanged.new(walker.jog_mode))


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
	if not _demo_mode and not user_args().has(PRACTICE_ARG):
		ids.assign(DEFAULT_ENEMIES)
	for arg in user_args():
		if arg.begins_with(ENEMIES_ARG):
			ids.clear()
			for id in arg.trim_prefix(ENEMIES_ARG).split(",", false):
				ids.append(StringName(id))
	return ids


func _on_bout_ended(event: BoutEnded) -> void:
	print("Bout %s" % ("won" if event.won else "lost"))
	if _demo_mode or practising:
		return
	get_tree().create_timer(RESTART_SECONDS).timeout.connect(_restart)


func _restart() -> void:
	if get_tree().current_scene == self:
		get_tree().reload_current_scene()


func _on_net_tangled(event: NetTangled) -> void:
	if event.target == walker:
		rig.sim.tangle(event.seconds)


func _add_environment() -> void:
	if ResourceLoader.exists(ARENA_SCENE_PATH):
		var arena := (load(ARENA_SCENE_PATH) as PackedScene).instantiate()
		arena.name = "Arena"
		add_child(arena)
		return
	add_child(FallbackArena.build())
