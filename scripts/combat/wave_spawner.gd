class_name WaveSpawner
extends Node
## Spawns waves of enemies in a ring around `anchor`. A wave is a shuffled queue of enemy types released one per
## `spawn_interval`; nothing spawns while `max_alive` enemies are up. When a wave's last enemy dies the next one starts
## after its intermission. Past the last authored wave the final one repeats, larger each time.

enum Phase { IDLE, INTERMISSION, SPAWNING, CLEARING }

@export var waves: Array[WaveDef] = []
@export var max_alive: int = 24
@export var spawn_radius_min: float = 16.0
@export var spawn_radius_max: float = 24.0
## Enemies spawn inside this rectangle (world X and Z) when it has an area.
@export var bounds: Rect2 = Rect2()
@export var ground_y: float = 0.0
## Each repeat of the final wave adds this fraction of its authored counts.
@export var escalation_per_repeat: float = 0.25
@export var rng_seed: int = 7
@export var auto_start: bool = true

var anchor: Node3D
var world: Node
var wave_number: int = 0
var spawned_total: int = 0
var phase: Phase = Phase.IDLE

var _rng := RandomNumberGenerator.new()
var _queue: Array[EnemyDef] = []
var _alive: Array[Enemy] = []
var _timer: float = 0.0
var _spawn_interval: float = 1.0


func _ready() -> void:
	_rng.seed = rng_seed
	if world == null:
		world = get_parent()


func _physics_process(delta: float) -> void:
	advance(delta)


func alive_count() -> int:
	_prune_alive()
	return _alive.size()


func queued_count() -> int:
	return _queue.size()


func start() -> void:
	if phase == Phase.IDLE:
		_enter_intermission(_wave_def_for(wave_number + 1))


func advance(delta: float) -> void:
	if waves.is_empty():
		return
	_prune_alive()
	match phase:
		Phase.IDLE:
			if auto_start:
				start()
		Phase.INTERMISSION:
			_timer -= delta
			if _timer <= 0.0:
				_begin_wave()
		Phase.SPAWNING:
			_advance_spawning(delta)
		Phase.CLEARING:
			if _alive.is_empty():
				EventBus.emit(WaveCleared.new(wave_number))
				_enter_intermission(_wave_def_for(wave_number + 1))


func clear_enemies() -> void:
	for enemy in _alive.duplicate():
		if is_instance_valid(enemy):
			enemy.remove_from_group(Enemy.GROUP)
			enemy.queue_free()
	_alive.clear()


## The authored wave a wave number plays; numbers past the end repeat the last.
func _wave_def_for(number: int) -> WaveDef:
	return waves[mini(number, waves.size()) - 1]


func _repeat_scale(number: int) -> float:
	return 1.0 + escalation_per_repeat * maxi(number - waves.size(), 0)


func _enter_intermission(next_wave: WaveDef) -> void:
	phase = Phase.INTERMISSION
	_timer = next_wave.intermission_seconds


func _begin_wave() -> void:
	wave_number += 1
	var def := _wave_def_for(wave_number)
	_spawn_interval = def.spawn_interval
	_queue = _build_queue(def, _repeat_scale(wave_number))
	_timer = 0.0
	phase = Phase.SPAWNING
	EventBus.emit(WaveStarted.new(wave_number, _queue.size()))


func _build_queue(def: WaveDef, scale: float) -> Array[EnemyDef]:
	var queue: Array[EnemyDef] = []
	for entry in def.entries:
		for _copy in ceili(entry.count * scale):
			queue.append(entry.enemy)
	for index in range(queue.size() - 1, 0, -1):
		var swap_with := _rng.randi_range(0, index)
		var held := queue[index]
		queue[index] = queue[swap_with]
		queue[swap_with] = held
	return queue


func _advance_spawning(delta: float) -> void:
	_timer -= delta
	while _timer <= 0.0 and not _queue.is_empty() and _alive.size() < max_alive:
		_spawn(_queue.pop_back())
		_timer += _spawn_interval
	if _timer < 0.0:
		_timer = 0.0
	if _queue.is_empty():
		phase = Phase.CLEARING


func _spawn(def: EnemyDef) -> void:
	var enemy := Enemy.create(def, anchor)
	world.add_child(enemy)
	enemy.global_position = _spawn_position(def)
	_alive.append(enemy)
	spawned_total += 1


func _spawn_position(def: EnemyDef) -> Vector3:
	var centre := anchor.global_position if anchor != null else Vector3.ZERO
	var angle := _rng.randf() * TAU
	var radius := _rng.randf_range(spawn_radius_min, spawn_radius_max)
	var x := centre.x + cos(angle) * radius
	var z := centre.z + sin(angle) * radius
	if bounds.has_area():
		x = clampf(x, bounds.position.x, bounds.end.x)
		z = clampf(z, bounds.position.y, bounds.end.y)
	return Vector3(x, ground_y + def.hit_radius, z)


func _prune_alive() -> void:
	var index := _alive.size() - 1
	while index >= 0:
		var enemy := _alive[index]
		if not is_instance_valid(enemy) or enemy.dead or enemy.is_queued_for_deletion():
			_alive.remove_at(index)
		index -= 1
