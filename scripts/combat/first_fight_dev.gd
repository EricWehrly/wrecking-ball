class_name FirstFightDev
extends Node3D
## Dev arena for Milestone 1.3 (docs/FIRST_FIGHT.md): the real ball with guns, waves of greybox enemies, drops you roll
## over to collect. Movement and camera are the normal Phantom/GUIDE rig. The shortcuts below read raw keys, like the
## other dev scenes.
##
## + / -        add / remove 10 guns          1 2 3 4   set the gun count to 10 / 50 / 100 / 200
## [ / ]        slower / faster beat           H         restore every bond
## K            kill every enemy               F         hold fire on / off

const STARTER_GUNS := 12
const BURST := 10
const BEAT_STEP := 0.25
const HUD_REFRESH_SECONDS := 0.1
const LOADOUT_PATTERN: Array[String] = [
	"res://resources/combat/gun_pistol.tres",
	"res://resources/combat/gun_pistol.tres",
	"res://resources/combat/gun_rifle.tres",
	"res://resources/combat/gun_pistol.tres",
	"res://resources/combat/gun_rifle.tres",
	"res://resources/combat/gun_cannon.tres",
]
const COUNT_PRESETS := {KEY_1: 10, KEY_2: 50, KEY_3: 100, KEY_4: 200}

var kills: int = 0
var breakaways: int = 0

@onready var _ball: Ball = $Ball
@onready var _rig: GunRig = $Ball/GunRig
@onready var _combat: CombatController = $Ball/CombatController
@onready var _spawner: WaveSpawner = $Spawner
@onready var _dropper: GunDropper = $Dropper
@onready var _camera_rig: PlayerCameraRig = $CameraRig
@onready var _readout: DevReadout = $Hud/Readout

var _loadout: Array[GunSpec] = []
var _hud_timer: float = 0.0


func _ready() -> void:
	for path in LOADOUT_PATTERN:
		_loadout.append(load(path))
	_spawner.anchor = _ball
	_spawner.world = self
	_dropper.anchor = _ball
	_dropper.world = self
	_camera_rig.set_target(_ball)
	EventBus.subscribe(EnemyDied, _on_enemy_died)
	EventBus.subscribe(GunBrokeAway, _on_gun_broke_away)
	GunLoadout.add_guns(_ball, _rig, STARTER_GUNS, _loadout)
	_refresh_hud()


func _exit_tree() -> void:
	EventBus.unsubscribe(EnemyDied, _on_enemy_died)
	EventBus.unsubscribe(GunBrokeAway, _on_gun_broke_away)


func _process(delta: float) -> void:
	_hud_timer -= delta
	if _hud_timer <= 0.0:
		_hud_timer = HUD_REFRESH_SECONDS
		_refresh_hud()


func _unhandled_key_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	if COUNT_PRESETS.has(key_event.keycode):
		set_gun_count(COUNT_PRESETS[key_event.keycode])
		return
	match key_event.keycode:
		KEY_EQUAL, KEY_KP_ADD:
			set_gun_count(_rig.attached_count() + BURST)
		KEY_MINUS, KEY_KP_SUBTRACT:
			set_gun_count(_rig.attached_count() - BURST)
		KEY_BRACKETLEFT:
			_combat.beat_seconds += BEAT_STEP
		KEY_BRACKETRIGHT:
			_combat.beat_seconds = maxf(_combat.beat_seconds - BEAT_STEP, BeatClock.MIN_BEAT_SECONDS)
		KEY_H:
			_combat.bonds.restore_all()
		KEY_K:
			_spawner.clear_enemies()
		KEY_F:
			_combat.enabled = not _combat.enabled


## Adds or removes guns until the ball carries `count` (capped by the socket lattice).
func set_gun_count(count: int) -> void:
	var target := clampi(count, 0, GunRig.SOCKET_CAPACITY)
	var current := _rig.attached_count()
	if target > current:
		GunLoadout.add_guns(_ball, _rig, target - current, _loadout)
	elif target < current:
		GunLoadout.remove_guns(_rig, current - target)


func status_text() -> String:
	var spawner_phase: String = WaveSpawner.Phase.keys()[_spawner.phase]
	return "\n".join([
		"guns %d | bond %.0f / %.0f | ball radius %.2f m | broke away %d" % [
			_rig.attached_count(), _combat.bond_total(), _combat.bond_maximum(), _rig.shell_radius(), breakaways,
		],
		"wave %d (%s) | enemies %d + %d queued | kills %d | uncollected guns %d" % [
			_spawner.wave_number, spawner_phase.to_lower(), _spawner.alive_count(), _spawner.queued_count(),
			kills, _dropper.uncollected_count(),
		],
		"beat %d [%s] %.2f s | shots/s %.1f | targets %d | rays/tick %d | fire %s" % [
			_combat.clock.beat_number(), _tick_ruler(), _combat.beat_seconds, _combat.shots_per_second,
			_combat.targets_last_tick, _combat.physics_queries_last_tick, "on" if _combat.enabled else "HELD",
		],
		"+/- guns 1-4 set 10/50/100/200 [ ] beat H bonds K kill F hold fire | Home hub",
	])


func _refresh_hud() -> void:
	_readout.text = status_text()


func _tick_ruler() -> String:
	var current := _combat.clock.tick_index % BeatClock.TICKS_PER_BEAT
	var ruler := ""
	for tick in BeatClock.TICKS_PER_BEAT:
		ruler += "#" if tick == current else "."
	return ruler


func _on_enemy_died(_event: EnemyDied) -> void:
	kills += 1


func _on_gun_broke_away(event: GunBrokeAway) -> void:
	if event.ball == _ball:
		breakaways += 1
