class_name RagdollBudget
extends Node
## Owns the ragdolls of a scene: takes rigs from the pool, keeps the number of simulating ones under
## `config.max_active` (oldest first), freezes rigs that went to sleep or ran too long, and releases the oldest frozen
## ones. Every threshold is data (RagdollBudgetConfig). Raises RagdollSettled, RagdollFrozen and RagdollReleased on
## EventBus (the last two from the rig).

var config: RagdollBudgetConfig
var pool: RagdollPool
var world: Node

var _active: Array[RagdollRig] = []
var _frozen: Array[RagdollRig] = []
var _tick: int = 0
var _settled_reported: Dictionary = {}


static func create(p_world: Node, p_pool: RagdollPool, p_config: RagdollBudgetConfig) -> RagdollBudget:
	var budget := RagdollBudget.new()
	budget.world = p_world
	budget.pool = p_pool
	budget.config = p_config
	budget.name = "RagdollBudget"
	p_world.add_child(budget)
	return budget


func active_count() -> int:
	return _active.size()


func frozen_count() -> int:
	return _frozen.size()


func active_rigs() -> Array[RagdollRig]:
	return _active


## Kills a doll at `at`: from the pool, struck by `impulse`. Returns the rig. Over the cap, the oldest active rig is
## frozen (or released) first.
func spawn(at: Transform3D, impulse: Vector3 = Vector3.ZERO) -> RagdollRig:
	_enforce_cap(config.max_active - 1)
	var rig := pool.acquire()
	rig.activate(world, at, impulse)
	_active.append(rig)
	return rig


func clear() -> void:
	for rig in _active:
		pool.release(rig)
	for rig in _frozen:
		pool.release(rig)
	_active.clear()
	_frozen.clear()
	_settled_reported.clear()


func _exit_tree() -> void:
	pool.clear()


func _physics_process(delta: float) -> void:
	_tick += 1
	for rig in _active:
		rig.age += delta
	if _tick % maxi(config.poll_every_ticks, 1) != 0:
		return
	var poll_seconds := delta * config.poll_every_ticks
	var index := 0
	while index < _active.size():
		var rig := _active[index]
		if _poll(rig, poll_seconds):
			_active.remove_at(index)
		else:
			index += 1
	_enforce_frozen_cap()


## Returns true when the rig left the active list.
func _poll(rig: RagdollRig, poll_seconds: float) -> bool:
	if rig.is_asleep():
		rig.asleep_seconds += poll_seconds
		if not _settled_reported.has(rig):
			_settled_reported[rig] = true
			EventBus.emit(RagdollSettled.new(rig, rig.age))
	else:
		rig.asleep_seconds = 0.0
	var slept_enough := config.freeze_after_asleep_seconds > 0.0 and rig.asleep_seconds >= config.freeze_after_asleep_seconds
	var too_old := config.freeze_after_age_seconds > 0.0 and rig.age >= config.freeze_after_age_seconds
	if not slept_enough and not too_old:
		return false
	_freeze(rig)
	return true


func _freeze(rig: RagdollRig) -> void:
	_settled_reported.erase(rig)
	rig.freeze(config.freeze_mode)
	_frozen.append(rig)


func _enforce_cap(allowed: int) -> void:
	if config.max_active <= 0:
		return
	while _active.size() > maxi(allowed, 0):
		var oldest: RagdollRig = _active.pop_front()
		if config.overflow == RagdollBudgetConfig.Overflow.FREEZE_OLDEST:
			_freeze(oldest)
		else:
			_settled_reported.erase(oldest)
			pool.release(oldest)
	_enforce_frozen_cap()


func _enforce_frozen_cap() -> void:
	if config.max_frozen <= 0:
		return
	while _frozen.size() > config.max_frozen:
		pool.release(_frozen.pop_front())
