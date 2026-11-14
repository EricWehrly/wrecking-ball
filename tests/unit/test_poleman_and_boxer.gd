extends GutTest
## The pole-hook holds his opponent's ball at the pole's length (pushes it off if it closes, drags
## it back if it pulls away), twists it to roll her off, and lets go when struck, when wrenched too
## far, or in time. The boxer grabs someone on the same ball, holds them in front of him, then
## throws them off; striking him breaks the hold.

const DELTA := 1.0 / 60.0

var _events: Array = []


func before_each() -> void:
	_events.clear()
	for type in [HookSet, HookReleased, GrappleStarted, GrappleEnded]:
		EventBus.subscribe(type, _record)


func after_each() -> void:
	for type in [HookSet, HookReleased, GrappleStarted, GrappleEnded]:
		EventBus.unsubscribe(type, _record)


func _record(event: Object) -> void:
	_events.append(event)


func _of(type: Variant) -> Array:
	return _events.filter(func is_type(event: Object) -> bool: return is_instance_of(event, type))


func _raft(at: Vector3, radius: float) -> RaftFrame:
	var raft := RaftFrame.new()
	raft.radius = radius
	add_child_autofree(raft)
	raft.set_physics_process(false)
	raft.float_at(at)
	return raft


func _walker(raft: RaftFrame, direction: Vector3) -> RaftWalker:
	var walker := RaftWalker.new()
	add_child_autofree(walker)
	walker.set_physics_process(false)
	walker.home_raft = raft
	walker.place_on(raft, direction, Vector3.FORWARD)
	return walker


func _enemy(id: StringName, raft: RaftFrame, direction: Vector3, target: RaftWalker) -> RaftEnemy:
	var enemy := RaftEnemy.new()
	enemy.setup(EnemyArchetypes.by_id(id), raft, target, 7)
	add_child_autofree(enemy)
	enemy.set_physics_process(false)
	enemy.place_on(raft, direction, target.global_position - raft.center())
	enemy.face_toward(target.global_position, 10.0)
	return enemy


func _gap(holder: RaftEnemy, hook: PoleHook) -> float:
	var along := hook.hook_point() - hook.hands()
	along.y = 0.0
	return along.length()


func _hooked(their_x: float) -> Array:
	var their_raft := _raft(Vector3(their_x, 0.0, 0.0), 1.9)
	var hero := _walker(their_raft, Vector3.UP)
	var my_raft := _raft(Vector3.ZERO, 1.4)
	var poleman := _enemy(&"poleman", my_raft, Vector3(0.4, 1.0, 0.0), hero)
	assert_true(poleman.can_hook(), "in reach")
	assert_true(poleman._try_hook())
	var hook := poleman._hook
	hook.set_physics_process(false)
	return [poleman, hook, their_raft, hero, my_raft]


func _run(hook: PoleHook, rafts: Array, seconds: float) -> void:
	for step in int(seconds / DELTA):
		hook.tick(DELTA)
		for raft in rafts:
			(raft as RaftFrame).drift(DELTA)
		if hook.is_queued_for_deletion():
			return


func test_a_ball_that_closes_is_pushed_off_to_the_poles_length() -> void:
	var set := _hooked(4.0)
	var hook: PoleHook = set[1]
	var before := _gap(set[0], hook)
	assert_lt(before, PoleHook.LENGTH - 0.3, "starts inside the pole")
	_run(hook, [set[2], set[4]], 2.0)
	assert_almost_eq(_gap(set[0], hook), PoleHook.LENGTH, 0.4, "held off at the pole's length")
	assert_eq(_of(HookSet).size(), 1)


func test_a_ball_that_pulls_away_is_dragged_back() -> void:
	var set := _hooked(4.0)
	var hook: PoleHook = set[1]
	var their_raft: RaftFrame = set[2]
	_run(hook, [their_raft, set[4]], 1.0)
	their_raft.velocity = Vector3(1.5, 0.0, 0.0)
	_run(hook, [their_raft, set[4]], 1.5)
	assert_almost_eq(_gap(set[0], hook), PoleHook.LENGTH, 0.5, "not let go")
	assert_eq(_of(HookReleased).size(), 0)


func test_he_twists_the_ball_to_roll_her_away_from_him() -> void:
	var set := _hooked(4.0)
	var hook: PoleHook = set[1]
	var their_raft: RaftFrame = set[2]
	_run(hook, [their_raft, set[4]], 1.0)
	var away := their_raft.center() - (set[0] as RaftEnemy).global_position
	away.y = 0.0
	assert_gt(their_raft.top_velocity().dot(away.normalized()), 0.3, "its top rolls away from him")


func test_he_lets_go_when_struck_or_in_time() -> void:
	var set := _hooked(4.0)
	var poleman: RaftEnemy = set[0]
	EventBus.emit(BallHitFighter.new(poleman, Vector3.RIGHT, false, false))
	assert_eq(_of(HookReleased).size(), 1, "struck")
	assert_false(poleman.is_hooking())
	var second := _hooked(4.0)
	var hook: PoleHook = second[1]
	for step in int((poleman.archetype.hook_seconds + 0.1) / DELTA):
		hook.tick(DELTA)
	assert_eq(_of(HookReleased).size(), 2, "and in time")


func test_too_far_to_hook() -> void:
	var their_raft := _raft(Vector3(12.0, 0.0, 0.0), 1.9)
	var hero := _walker(their_raft, Vector3.UP)
	var poleman := _enemy(&"poleman", _raft(Vector3.ZERO, 1.4), Vector3.UP, hero)
	assert_false(poleman.can_hook())


func _grapple() -> Array:
	var raft := _raft(Vector3.ZERO, 3.0)
	var hero := _walker(raft, Vector3(0.0, 1.0, 0.15))
	var boxer := _enemy(&"boxer", raft, Vector3(0.0, 1.0, -0.15), hero)
	var distance := boxer.global_position.distance_to(hero.global_position)
	assert_true(boxer.can_grab(distance), "same ball, in range")
	assert_true(boxer._try_grab(distance))
	var hold := boxer._hold
	hold.set_physics_process(false)
	return [boxer, hold, hero, raft]


func test_the_boxer_holds_then_throws_her_off_the_ball() -> void:
	var set := _grapple()
	var boxer: RaftEnemy = set[0]
	var hold: GrappleHold = set[1]
	var hero: RaftWalker = set[2]
	for step in int(GrappleHold.HOLD_SECONDS * 0.5 / DELTA):
		hold.tick(DELTA)
		hero.walk(Vector3(0.0, 0.0, 1.0), DELTA)
	var held_at := boxer.global_position + boxer.facing() * GrappleHold.HOLD_DISTANCE
	assert_lt(hero.global_position.distance_to(held_at), 0.3, "pinned in front of him, however she struggles")
	for step in int(GrappleHold.HOLD_SECONDS / DELTA):
		hold.tick(DELTA)
		if hold.is_queued_for_deletion():
			break
	var ended := _of(GrappleEnded)
	assert_eq(ended.size(), 1)
	assert_true((ended[0] as GrappleEnded).thrown, "thrown")
	assert_true(hero.airborne, "off her feet")
	assert_gt(RaftFrame.tangent(hero.velocity, hero.up()).dot(RaftFrame.tangent(hero.global_position - boxer.global_position, hero.up())), 1.0, "away from him")


func test_striking_the_boxer_breaks_his_hold() -> void:
	var set := _grapple()
	EventBus.emit(BallHitFighter.new(set[0], Vector3.RIGHT, false, false))
	var ended := _of(GrappleEnded)
	assert_eq(ended.size(), 1)
	assert_false((ended[0] as GrappleEnded).thrown, "broken, not thrown")
	assert_false((set[2] as RaftWalker).is_tangled(), "and she can move")


func test_no_grab_across_the_water() -> void:
	var hero := _walker(_raft(Vector3(5.0, 0.0, 0.0), 1.9), Vector3.UP)
	var boxer := _enemy(&"boxer", _raft(Vector3.ZERO, 1.4), Vector3.UP, hero)
	assert_false(boxer.can_grab(0.5), "she's on another ball")
