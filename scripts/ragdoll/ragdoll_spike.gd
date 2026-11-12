extends Node3D
## Dev scene for the ragdoll seam (docs/RAGDOLL_SPIKE.md). Standing capsules are the "alive" placeholder; killing one
## swaps it for a ragdoll from the pool, struck by a strong random impulse. Roll the push ball through them with WASD
## (camera-relative). Keys: 1/2/3 spawn 10/50/100 alive, K kill all alive, N kill the nearest, C clear everything,
## P ragdoll-vs-ragdoll collision, B bone count (3/6/11/15), G gravity mode (engine / GravityBody / batched),
## F freeze mode (static / ghost / bake), M max active (unlimited/20/40/100), T tilt the arena 25 degrees with gravity,
## H drop a generated human (assets/characters) driven by an 11-bone ragdoll through the committed skeleton map.
## The camera is a throwaway follow camera, not the game camera.

const BONE_COUNTS := [3, 6, 11, 15]
const MAX_ACTIVE_STEPS := [0, 20, 40, 100]
const GRAVITY_NAMES := ["engine", "GravityBody per limb", "batched"]
const FREEZE_NAMES := ["static (collides)", "ghost", "bake (mesh only)"]
const SPAWN_SIZE := Vector2(20.0, 22.0)
const SPAWN_CENTER := Vector3(0.0, 0.0, -20.0)
const ALIVE_HEIGHT := 1.2
const SHOT_SPEED := 25.0
const TILT_DEGREES := 25.0
const GRAVITY_STRENGTH := 20.0
const FRAME_WINDOW := 120
const HUMAN_PATHS := ["res://assets/characters/bruiser.glb", "res://assets/characters/scrapper.glb", "res://assets/characters/lanky.glb"]
const HUMAN_HEIGHTS := [1.3, 1.05, 1.45]
const HUMAN_MAP := "res://resources/ragdoll/game_engine_to_humanoid_11.tres"

@onready var _arena: Node3D = $Arena
@onready var _ball: RagdollSpikeBall = $Ball
@onready var _camera: Camera3D = $Camera3D
@onready var _readout: DevReadout = $Hud/Readout

var _bone_index: int = 2
var _collide: bool = false
var _gravity_mode: RagdollConfig.GravityMode = RagdollConfig.GravityMode.ENGINE
var _max_active_index: int = 1
var _tilted: bool = false
var _alive: Array[Node3D] = []
var _alive_mesh: CapsuleMesh
var _pool: RagdollPool
var _budget: RagdollBudget
var _budget_config := RagdollBudgetConfig.new()
var _frame_ms: Array[float] = []
var _last_usec: int = 0
var _event_counts := {"activated": 0, "settled": 0, "frozen": 0, "released": 0}
var _rng := RandomNumberGenerator.new()
var _humans: Array[Dictionary] = []
var _human_index: int = 0


func _ready() -> void:
	_alive_mesh = CapsuleMesh.new()
	_alive_mesh.radius = 0.25
	_alive_mesh.height = ALIVE_HEIGHT
	_budget_config.freeze_mode = RagdollConfig.FreezeMode.BAKE
	EventBus.subscribe(RagdollActivated, _on_activated)
	EventBus.subscribe(RagdollSettled, _on_settled)
	EventBus.subscribe(RagdollFrozen, _on_frozen)
	EventBus.subscribe(RagdollReleased, _on_released)
	_apply_budget_steps()
	_rebuild()


func _exit_tree() -> void:
	EventBus.unsubscribe(RagdollActivated, _on_activated)
	EventBus.unsubscribe(RagdollSettled, _on_settled)
	EventBus.unsubscribe(RagdollFrozen, _on_frozen)
	EventBus.unsubscribe(RagdollReleased, _on_released)
	Gravity.reset()


func _physics_process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _last_usec > 0:
		_frame_ms.append((now - _last_usec) / 1000.0)
		if _frame_ms.size() > FRAME_WINDOW:
			_frame_ms.pop_front()
	_last_usec = now


func _process(_delta: float) -> void:
	var offset := Vector3(0.0, 4.0, 9.0)
	_camera.global_position = _camera.global_position.lerp(_ball.global_position + offset, 0.1)
	_camera.look_at(_ball.global_position, Vector3.UP)
	_ball.drive = _camera.global_basis * GameplayInputScheme.movement()
	_readout.text = _status_text()


func _unhandled_key_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	match key_event.keycode:
		KEY_1:
			_spawn_alive(10)
		KEY_2:
			_spawn_alive(50)
		KEY_3:
			_spawn_alive(100)
		KEY_K:
			_kill_all()
		KEY_N:
			_kill_nearest()
		KEY_C:
			_clear_all()
		KEY_P:
			_collide = not _collide
			_rebuild()
		KEY_B:
			_bone_index = (_bone_index + 1) % BONE_COUNTS.size()
			_rebuild()
		KEY_G:
			_gravity_mode = ((_gravity_mode + 1) % GRAVITY_NAMES.size()) as RagdollConfig.GravityMode
			_rebuild()
		KEY_F:
			_budget_config.freeze_mode = ((_budget_config.freeze_mode + 1) % FREEZE_NAMES.size()) as RagdollConfig.FreezeMode
		KEY_M:
			_max_active_index = (_max_active_index + 1) % MAX_ACTIVE_STEPS.size()
			_apply_budget_steps()
		KEY_T:
			_toggle_tilt()
		KEY_H:
			_drop_human()


func _rebuild() -> void:
	if _budget != null:
		_budget.clear()
		_budget.queue_free()
	if _pool != null:
		_pool.clear()
	var config := RagdollConfig.new()
	config.collide_with_other_ragdolls = _collide
	config.gravity_mode = _gravity_mode
	_pool = RagdollPool.new(RagdollSpec.humanoid(BONE_COUNTS[_bone_index], ALIVE_HEIGHT), config)
	_budget = RagdollBudget.create(_arena, _pool, _budget_config)


func _apply_budget_steps() -> void:
	_budget_config.max_active = MAX_ACTIVE_STEPS[_max_active_index]


func _spawn_alive(count: int) -> void:
	for index in count:
		var capsule := MeshInstance3D.new()
		capsule.mesh = _alive_mesh
		_arena.add_child(capsule)
		var local := Vector3(
			SPAWN_CENTER.x + _rng.randf_range(-0.5, 0.5) * SPAWN_SIZE.x, ALIVE_HEIGHT * 0.5,
			SPAWN_CENTER.z + _rng.randf_range(-0.5, 0.5) * SPAWN_SIZE.y,
		)
		capsule.position = local
		_alive.append(capsule)


func _kill_all() -> void:
	for capsule in _alive:
		_kill(capsule)
	_alive.clear()


func _kill_nearest() -> void:
	var nearest: Node3D
	var nearest_distance := INF
	for capsule in _alive:
		var distance := capsule.global_position.distance_to(_ball.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = capsule
	if nearest != null:
		_alive.erase(nearest)
		_kill(nearest)


func _kill(capsule: Node3D) -> void:
	var feet := capsule.global_transform * Vector3(0.0, -ALIVE_HEIGHT * 0.5, 0.0)
	capsule.queue_free()
	var direction := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.1, 0.8), _rng.randf_range(-1, 1)).normalized()
	var impulse := _arena.global_basis * direction * SHOT_SPEED * _pool.spec.total_mass
	var at := Transform3D(_arena.global_basis * Basis(Vector3.UP, _rng.randf() * TAU), feet)
	_budget.spawn(at, impulse)


func _drop_human() -> void:
	var path: String = HUMAN_PATHS[_human_index % HUMAN_PATHS.size()]
	var height: float = HUMAN_HEIGHTS[_human_index % HUMAN_PATHS.size()]
	_human_index += 1
	if not FileAccess.file_exists(path):
		return
	var state := GLTFState.new()
	var document := GLTFDocument.new()
	if document.append_from_file(path, state) != OK:
		return
	var root := document.generate_scene(state) as Node3D
	add_child(root)
	var skeleton: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	var config := RagdollConfig.new()
	config.gravity_mode = _gravity_mode
	var rig := RagdollRig.create(RagdollSpec.humanoid(11, height), config)
	var driver := RagdollSkinDriver.new()
	add_child(driver)
	driver.bind(skeleton, rig, load(HUMAN_MAP), height)
	var ahead := _ball.global_position + Vector3(0.0, 0.0, -6.0)
	var direction := Vector3(_rng.randf_range(-1, 1), 0.4, _rng.randf_range(-1, 1)).normalized()
	rig.activate(_arena, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), ahead), direction * SHOT_SPEED * rig.spec.total_mass)
	_humans.append({"root": root, "driver": driver, "rig": rig})


func _clear_humans() -> void:
	for human in _humans:
		human.driver.queue_free()
		human.root.queue_free()
		human.rig.release()
		human.rig.free()
	_humans.clear()


func _clear_all() -> void:
	for capsule in _alive:
		capsule.queue_free()
	_alive.clear()
	_clear_humans()
	_budget.clear()


func _toggle_tilt() -> void:
	_clear_all()
	_tilted = not _tilted
	_arena.basis = Basis(Vector3.RIGHT, deg_to_rad(TILT_DEGREES if _tilted else 0.0))
	var down := _arena.basis * Vector3.DOWN
	var frame := GravityFrame.new(down, GRAVITY_STRENGTH)
	Gravity.set_channel_frame(&"world", frame, 0.0)
	_ball.set_gravity_override(frame, 0.0)
	_ball.global_position = _arena.global_basis * Vector3(0.0, 1.0, 0.0)


func _status_text() -> String:
	var bodies := 0
	var awake := 0
	for rig in _budget.active_rigs():
		bodies += rig.body_count()
		awake += rig.awake_body_count()
	return "alive %d | ragdolls active %d (limbs %d, awake %d) frozen %d parked %d | frame %.2f ms avg %.2f p95 | physics monitor %.2f ms\n%d bones, ragdoll-vs-ragdoll %s, gravity %s, freeze %s, max active %s, tilt %s | events: activated %d settled %d frozen %d released %d\npool builds %d reuses %d" % [
		_alive.size(), _budget.active_count(), bodies, awake, _budget.frozen_count(), _pool.parked_count(),
		_average(_frame_ms), _p95(_frame_ms), Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		BONE_COUNTS[_bone_index], "on" if _collide else "off", GRAVITY_NAMES[_gravity_mode],
		FREEZE_NAMES[_budget_config.freeze_mode], "unlimited" if _budget_config.max_active == 0 else str(_budget_config.max_active),
		"on" if _tilted else "off", _event_counts.activated, _event_counts.settled, _event_counts.frozen,
		_event_counts.released, _pool.builds, _pool.reuses,
	]


func _average(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var total := 0.0
	for value in values:
		total += value
	return total / values.size()


func _p95(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[int(sorted.size() * 0.95)]


func _on_activated(_event: RagdollActivated) -> void:
	_event_counts.activated += 1


func _on_settled(_event: RagdollSettled) -> void:
	_event_counts.settled += 1


func _on_frozen(_event: RagdollFrozen) -> void:
	_event_counts.frozen += 1


func _on_released(_event: RagdollReleased) -> void:
	_event_counts.released += 1
