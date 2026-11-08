extends GutTest
## RagdollPool and RagdollBudget: the cap, oldest-first eviction, freezing by sleep and by age, pool reuse, events.

var _world: Node3D
var _pool: RagdollPool
var _budget: RagdollBudget
var _budget_config: RagdollBudgetConfig
var _settled: Array[RagdollSettled] = []
var _frozen: Array[RagdollFrozen] = []
var _released: Array[RagdollReleased] = []


func before_each() -> void:
	_settled.clear()
	_frozen.clear()
	_released.clear()
	EventBus.subscribe(RagdollSettled, _on_settled)
	EventBus.subscribe(RagdollFrozen, _on_frozen)
	EventBus.subscribe(RagdollReleased, _on_released)
	_world = Node3D.new()
	add_child_autofree(_world)
	_pool = RagdollPool.new(RagdollSpec.humanoid(3), RagdollConfig.new())
	_budget_config = RagdollBudgetConfig.new()
	_budget = RagdollBudget.create(_world, _pool, _budget_config)


func after_each() -> void:
	EventBus.reset()


func _on_settled(event: RagdollSettled) -> void:
	_settled.append(event)


func _on_frozen(event: RagdollFrozen) -> void:
	_frozen.append(event)


func _on_released(event: RagdollReleased) -> void:
	_released.append(event)


func _spawn(count: int) -> Array[RagdollRig]:
	var rigs: Array[RagdollRig] = []
	for index in count:
		rigs.append(_budget.spawn(Transform3D(Basis.IDENTITY, Vector3(index * 2.0, 5.0, 0.0))))
	return rigs


func _advance(seconds: float) -> void:
	var tick := 1.0 / 60.0
	for step in int(seconds / tick):
		_budget._physics_process(tick)


func _only_the_cap_applies() -> void:
	_budget_config.freeze_after_age_seconds = 0.0
	_budget_config.freeze_after_asleep_seconds = 0.0


func test_the_cap_freezes_the_oldest_first() -> void:
	_budget_config.max_active = 3
	_only_the_cap_applies()
	var rigs := _spawn(5)
	assert_eq(_budget.active_count(), 3)
	assert_eq(_budget.frozen_count(), 2)
	assert_eq(rigs[0].state, RagdollRig.State.FROZEN)
	assert_eq(rigs[1].state, RagdollRig.State.FROZEN)
	assert_eq(rigs[4].state, RagdollRig.State.ACTIVE)
	assert_eq(_frozen.size(), 2)


func test_release_overflow_returns_the_oldest_to_the_pool() -> void:
	_budget_config.max_active = 2
	_budget_config.overflow = RagdollBudgetConfig.Overflow.RELEASE_OLDEST
	_spawn(5)
	assert_eq(_budget.active_count(), 2)
	assert_eq(_budget.frozen_count(), 0)
	assert_eq(_released.size(), 3)
	assert_eq(_pool.builds, 2, "each overflow rig was reused by the next spawn")


func test_zero_means_no_cap() -> void:
	_budget_config.max_active = 0
	_only_the_cap_applies()
	_spawn(8)
	assert_eq(_budget.active_count(), 8)


func test_a_rig_that_slept_long_enough_is_frozen_and_settled_is_reported() -> void:
	_budget_config.freeze_after_asleep_seconds = 0.3
	_budget_config.freeze_after_age_seconds = 0.0
	var rigs := _spawn(2)
	for limb in rigs[0].bodies:
		limb.sleeping = true
	_advance(0.2)
	assert_eq(rigs[0].state, RagdollRig.State.ACTIVE, "not asleep long enough yet")
	_advance(0.3)
	assert_eq(rigs[0].state, RagdollRig.State.FROZEN)
	assert_eq(rigs[1].state, RagdollRig.State.ACTIVE, "still awake")
	assert_eq(_settled.size(), 1)


func test_a_rig_that_never_sleeps_is_frozen_by_age() -> void:
	_budget_config.freeze_after_age_seconds = 1.0
	_budget_config.freeze_after_asleep_seconds = 0.0
	var rigs := _spawn(1)
	_advance(0.8)
	assert_eq(rigs[0].state, RagdollRig.State.ACTIVE)
	_advance(0.4)
	assert_eq(rigs[0].state, RagdollRig.State.FROZEN)


func test_frozen_rigs_beyond_the_limit_are_released_oldest_first() -> void:
	_budget_config.max_active = 1
	_budget_config.max_frozen = 2
	_only_the_cap_applies()
	var rigs := _spawn(6)
	assert_eq(_budget.frozen_count(), 2)
	assert_eq(_released.size(), 3)
	assert_eq(rigs[4].state, RagdollRig.State.FROZEN)
	assert_eq(_pool.builds, 3, "one active and two frozen rigs ever existed at once")


func test_released_rigs_are_reused_instead_of_rebuilt() -> void:
	_budget_config.max_active = 1
	_budget_config.overflow = RagdollBudgetConfig.Overflow.RELEASE_OLDEST
	_spawn(2)
	var builds_before := _pool.builds
	_spawn(10)
	assert_eq(_pool.builds, builds_before, "the one parked rig covers every later spawn")
	assert_gt(_pool.reuses, 5)


func test_a_disabled_pool_builds_every_time() -> void:
	_pool.enabled = false
	_budget_config.max_active = 1
	_budget_config.overflow = RagdollBudgetConfig.Overflow.RELEASE_OLDEST
	_spawn(4)
	assert_eq(_pool.builds, 4)
	assert_eq(_pool.parked_count(), 0)


func test_clear_returns_everything() -> void:
	_spawn(4)
	_budget.clear()
	assert_eq(_budget.active_count(), 0)
	assert_eq(_budget.frozen_count(), 0)
	assert_eq(_pool.parked_count(), 4)
