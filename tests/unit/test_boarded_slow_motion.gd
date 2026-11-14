extends GutTest
## When an enemy boards the hero's ball while she stands on it, the world slows for a moment and
## eases back; she keeps full speed. Only boardings of her ball, and not too often.

const DELTA := 1.0 / 60.0

var _slow: BoardedSlowMotion
var _hero: RaftWalker
var _raft: RaftFrame
var _other_raft: RaftFrame
var _enemy: RaftWalker


func before_each() -> void:
	_raft = _make_raft(Vector3.ZERO)
	_other_raft = _make_raft(Vector3(10.0, 0.0, 0.0))
	_hero = RaftWalker.new()
	_hero.home_raft = _raft
	add_child_autofree(_hero)
	_hero.set_physics_process(false)
	_hero.place_on(_raft, Vector3.UP, Vector3.FORWARD)
	_enemy = RaftWalker.new()
	_enemy.home_raft = _other_raft
	add_child_autofree(_enemy)
	_enemy.set_physics_process(false)
	_enemy.place_on(_raft, Vector3(0.5, 1.0, 0.0), Vector3.FORWARD)
	_slow = BoardedSlowMotion.new()
	add_child_autofree(_slow)
	_slow.set_process(false)
	_slow.watch(_hero)


func after_each() -> void:
	Engine.time_scale = 1.0
	BoardedSlowMotion.scale = 1.0


func _make_raft(at: Vector3) -> RaftFrame:
	var raft := RaftFrame.new()
	raft.radius = 1.9
	add_child_autofree(raft)
	raft.set_physics_process(false)
	raft.float_at(at)
	return raft


func _run(seconds: float) -> void:
	for step in int(seconds / DELTA):
		_slow.tick(DELTA)


func test_a_boarding_slows_the_world_but_not_the_hero() -> void:
	EventBus.emit(RaftLanded.new(_enemy, _raft, true))
	assert_almost_eq(Engine.time_scale, BoardedSlowMotion.WORLD_SCALE, 1e-4, "the world slows")
	var world_tick := DELTA * Engine.time_scale
	assert_almost_eq(BoardedSlowMotion.hero_delta(world_tick), DELTA, 1e-6, "she keeps full speed")


func test_it_eases_back_after_a_moment() -> void:
	EventBus.emit(RaftLanded.new(_enemy, _raft, true))
	_run(BoardedSlowMotion.HOLD_SECONDS * 0.5)
	assert_almost_eq(Engine.time_scale, BoardedSlowMotion.WORLD_SCALE, 1e-4, "held a moment")
	_run(BoardedSlowMotion.HOLD_SECONDS * 0.5 + BoardedSlowMotion.EASE_SECONDS * 0.5)
	assert_between(Engine.time_scale, BoardedSlowMotion.WORLD_SCALE + 0.05, 0.95, "easing back")
	_run(BoardedSlowMotion.EASE_SECONDS)
	assert_eq(Engine.time_scale, 1.0, "back to normal")
	assert_eq(BoardedSlowMotion.hero_delta(DELTA), DELTA)


func test_only_boarding_her_ball_while_she_is_on_it() -> void:
	EventBus.emit(RaftLanded.new(_enemy, _other_raft, true))
	assert_eq(Engine.time_scale, 1.0, "someone else's ball")
	EventBus.emit(RaftLanded.new(_enemy, _raft, false))
	assert_eq(Engine.time_scale, 1.0, "a hop on the spot isn't a boarding")
	EventBus.emit(RaftLanded.new(_hero, _raft, true))
	assert_eq(Engine.time_scale, 1.0, "her own landing")
	_hero.airborne = true
	EventBus.emit(RaftLanded.new(_enemy, _raft, true))
	assert_eq(Engine.time_scale, 1.0, "she's in the air")


func test_not_again_straight_away() -> void:
	EventBus.emit(RaftLanded.new(_enemy, _raft, true))
	_run(BoardedSlowMotion.HOLD_SECONDS + BoardedSlowMotion.EASE_SECONDS + 0.1)
	EventBus.emit(RaftLanded.new(_enemy, _raft, true))
	assert_eq(Engine.time_scale, 1.0, "cooling down")
	_run(BoardedSlowMotion.COOLDOWN_SECONDS)
	EventBus.emit(RaftLanded.new(_enemy, _raft, true))
	assert_lt(Engine.time_scale, 1.0, "ready again")


func test_leaving_restores_normal_time() -> void:
	EventBus.emit(RaftLanded.new(_enemy, _raft, true))
	remove_child(_slow)
	assert_eq(Engine.time_scale, 1.0)
	add_child(_slow)
