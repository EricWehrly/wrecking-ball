extends Node3D
## The sandbox hub: the default scene, for checking things in one place. A generated track lowered onto a big
## field, the real ball with starter guns on the Phantom/GUIDE rig, the HUD, and toggleable waves from
## `scripts/combat/`. Dev keys are the registry in `DebugKeys`; gameplay input stays GUIDE.

const TRACK_PRESET := TrackGenerator.GENTLE_ROAD
const TRACK_BALL_SCALE := 1.25
const TRACK_CLEARANCE := 3.0
const STARTER_GUNS := 12
const STATUS_REFRESH_SECONDS := 0.1
const LOADOUT_PATTERN: Array[String] = [
	"res://resources/combat/gun_pistol.tres",
	"res://resources/combat/gun_pistol.tres",
	"res://resources/combat/gun_rifle.tres",
	"res://resources/combat/gun_pistol.tres",
	"res://resources/combat/gun_rifle.tres",
	"res://resources/combat/gun_cannon.tres",
]

var track_seed: int = 3
var assembly: TrackAssembly
var kills: int = 0
var breakaways: int = 0

var _loadout: Array[GunSpec] = []
var _waves_enabled: bool = false
var _status_timer: float = 0.0

@onready var ball: Ball = $Ball
@onready var gun_rig: GunRig = $Ball/GunRig
@onready var combat: CombatController = $Ball/CombatController
@onready var camera_rig: PlayerCameraRig = $CameraRig
@onready var hud: Control = $HUD
@onready var pause_menu: Control = $PauseMenu
@onready var settings_panel: Control = $SettingsPanel
@onready var forward_indicator: Node3D = $ForwardIndicator
@onready var spawner: WaveSpawner = $Spawner
@onready var dropper: GunDropper = $Dropper
@onready var overlays: SandboxOverlays = $Overlays
@onready var mouse: GameplayMouse = $GameplayMouse
@onready var debug_menu: Control = $DebugMenu
@onready var track_holder: Node3D = $TrackHolder
@onready var status_readout: DevReadout = $Readouts/StatusReadout


func _ready() -> void:
	for path in LOADOUT_PATTERN:
		_loadout.append(load(path))
	camera_rig.set_target(ball)
	hud.set_ball(ball)
	pause_menu.settings_requested.connect(_show_settings)
	settings_panel.closed.connect(_on_settings_closed)
	settings_panel.forward_indicator_toggled.connect(_on_forward_indicator_toggled)
	overlays.control_host = $OverlayLayer
	mouse.watch(debug_menu)
	mouse.watch(settings_panel)
	overlays.world_host = self
	spawner.anchor = ball
	spawner.world = self
	dropper.anchor = ball
	dropper.world = self
	set_waves_enabled(false)
	EventBus.subscribe(EnemyDied, _on_enemy_died)
	EventBus.subscribe(GunBrokeAway, _on_gun_broke_away)
	build_track()
	respawn_ball()
	GunLoadout.add_guns(ball, gun_rig, STARTER_GUNS, _loadout)
	_refresh_status()


func _exit_tree() -> void:
	EventBus.unsubscribe(EnemyDied, _on_enemy_died)
	EventBus.unsubscribe(GunBrokeAway, _on_gun_broke_away)


func _process(delta: float) -> void:
	_status_timer -= delta
	if _status_timer <= 0.0:
		_status_timer = STATUS_REFRESH_SECONDS
		_refresh_status()


func _unhandled_key_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	var keycode := key_event.keycode if key_event.keycode != KEY_NONE else key_event.physical_keycode
	if press_debug_key(keycode):
		get_viewport().set_input_as_handled()


## Runs the registry entry bound to `keycode`. False when the key is not a hub key, or the hub ignores it
## right now (paused, or another overlay's key while an overlay is open).
func press_debug_key(keycode: Key) -> bool:
	var id := DebugKeys.id_for_key(keycode)
	if id == &"" or GameManager.is_paused:
		return false
	var entry: Dictionary = DebugKeys.entries()[id]
	match entry.kind:
		DebugKeys.Kind.OVERLAY:
			overlays.toggle(id, entry.scene)
		DebugKeys.Kind.WORLD:
			if overlays.is_open():
				return false
			get_tree().change_scene_to_file(entry.scene)
		DebugKeys.Kind.ACTION:
			if overlays.is_open():
				return false
			_run_action(id)
	return true


func build_track() -> void:
	for child in track_holder.get_children():
		track_holder.remove_child(child)
		child.queue_free()
	assembly = TrackAssembly.build(TrackGenerator.preset(TRACK_PRESET, track_seed, TRACK_BALL_SCALE))
	track_holder.add_child(assembly.root)
	track_holder.position = Vector3(0.0, TRACK_CLEARANCE - _lowest_point(), 0.0)


func respawn_ball() -> void:
	var spawn_point := assembly.spawn_transform(0).origin + track_holder.position
	ball.global_transform = Transform3D(Basis.IDENTITY, spawn_point)
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	ball.sleeping = false
	GameManager.set_spawn_position(spawn_point)
	GameManager.set_checkpoint(spawn_point)


func set_waves_enabled(enabled: bool) -> void:
	_waves_enabled = enabled
	spawner.process_mode = Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED
	if enabled and spawner.phase == WaveSpawner.Phase.IDLE:
		spawner.start()
	if not enabled:
		spawner.clear_enemies()


func waves_enabled() -> bool:
	return _waves_enabled


## Adds or removes guns until the ball carries `count` (capped by the socket lattice).
func set_gun_count(count: int) -> void:
	var target := clampi(count, 0, GunRig.SOCKET_CAPACITY)
	var current := gun_rig.attached_count()
	if target > current:
		GunLoadout.add_guns(ball, gun_rig, target - current, _loadout)
	elif target < current:
		GunLoadout.remove_guns(gun_rig, current - target)


func status_text() -> String:
	var phase_name: String = WaveSpawner.Phase.keys()[spawner.phase]
	return "\n".join([
		"guns %d | bond %.0f / %.0f | ball radius %.2f m | broke away %d" % [
			gun_rig.attached_count(), combat.bond_total(), combat.bond_maximum(), gun_rig.shell_radius(), breakaways,
		],
		"waves %s | wave %d (%s) | enemies %d + %d queued | kills %d | uncollected guns %d" % [
			"ON" if _waves_enabled else "off", spawner.wave_number, phase_name.to_lower(), spawner.alive_count(),
			spawner.queued_count(), kills, dropper.uncollected_count(),
		],
		"fire %s | track %s seed %d | speed %.1f m/s" % [
			"on" if combat.enabled else "HELD", TRACK_PRESET, track_seed, ball.linear_velocity.length(),
		],
	])


func _run_action(id: StringName) -> void:
	match id:
		&"waves":
			set_waves_enabled(not _waves_enabled)
		&"hold_fire":
			combat.enabled = not combat.enabled
		&"add_guns":
			set_gun_count(gun_rig.attached_count() + DebugKeys.GUN_STEP)
		&"remove_guns":
			set_gun_count(gun_rig.attached_count() - DebugKeys.GUN_STEP)
		&"new_track":
			track_seed = randi_range(1, 99999)
			build_track()
			respawn_ball()
		&"restore_bonds":
			combat.bonds.restore_all()


func _lowest_point() -> float:
	var lowest := INF
	for path in assembly.paths:
		for position in path.positions:
			lowest = minf(lowest, position.y)
	return lowest


func _refresh_status() -> void:
	status_readout.text = status_text()


func _show_settings() -> void:
	pause_menu.hide()
	settings_panel.show()


func _on_settings_closed() -> void:
	pause_menu.show()


func _on_forward_indicator_toggled(enabled: bool) -> void:
	forward_indicator.set_enabled(enabled)


func _on_enemy_died(_event: EnemyDied) -> void:
	kills += 1


func _on_gun_broke_away(event: GunBrokeAway) -> void:
	if event.ball == ball:
		breakaways += 1
