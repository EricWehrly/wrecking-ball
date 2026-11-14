extends GutTest
## The shield-basher's blows shove without wounding, he lunges into them, and braced he's a wall
## from the front. The veles lobs javelins on an arc that chip and shake a ball or wound a
## fighter, throws from range, and keeps his distance.

const DELTA := 1.0 / 60.0

var _hero_raft: RaftFrame
var _hero: RaftWalker
var _events: Array = []


func before_each() -> void:
	_events.clear()
	for type in [WoundTaken, FighterStruck, JavelinHit, RaftShaken]:
		EventBus.subscribe(type, _record)
	_hero_raft = _raft(Vector3.ZERO, 6.0)
	_hero = RaftWalker.new()
	add_child_autofree(_hero)
	_hero.set_physics_process(false)
	_hero.place_on(_hero_raft, Vector3.UP, Vector3.FORWARD)


func after_each() -> void:
	for type in [WoundTaken, FighterStruck, JavelinHit, RaftShaken]:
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


func _enemy(id: StringName, raft: RaftFrame, direction: Vector3) -> RaftEnemy:
	var enemy := RaftEnemy.new()
	var archetype := EnemyArchetypes.by_id(id).duplicate() as EnemyArchetype
	archetype.accuracy = 1.0
	enemy.setup(archetype, raft, _hero, 5)
	add_child_autofree(enemy)
	enemy.set_physics_process(false)
	enemy.place_on(raft, direction, _hero.global_position - enemy.global_position)
	return enemy


## Puts `enemy` in reach and facing the hero, then lands one blow.
func _land_blow(enemy: RaftEnemy) -> void:
	enemy.face_toward(_hero.global_position, 10.0)
	enemy.aim_point_world = _hero.global_position + _hero.up() * 1.0
	enemy._strike()


func test_the_basher_shoves_without_wounding() -> void:
	var basher := _enemy(&"basher", _hero_raft, Vector3(0.0, 1.0, -0.2))
	_land_blow(basher)
	assert_eq(_of(FighterStruck).size(), 1, "it landed")
	assert_eq(_of(WoundTaken).size(), 0, "no wound")
	assert_gt(_hero.stagger(), 0.5, "but a big shove")


func test_others_still_wound() -> void:
	var thug := _enemy(&"thug", _hero_raft, Vector3(0.0, 1.0, -0.2))
	_land_blow(thug)
	assert_eq(_of(WoundTaken).size(), 1)


func test_the_basher_lunges_into_his_bash() -> void:
	var basher := _enemy(&"basher", _hero_raft, Vector3(0.0, 1.0, -0.25))
	var start := basher.global_position
	var toward := RaftFrame.tangent(_hero.global_position - start, basher.up())
	_land_blow(basher)
	for step in 10:
		basher.walk(Vector3.ZERO, DELTA)
	assert_gt((basher.global_position - start).dot(toward), 0.1, "he drove in behind the shield")


func test_braced_he_is_a_wall_from_the_front() -> void:
	var basher := _enemy(&"basher", _hero_raft, Vector3(0.0, 1.0, -0.25))
	basher.face_toward(_hero.global_position, 10.0)
	assert_true(basher.is_braced())
	basher.push(-basher.facing() * 2.0)
	var from_front := basher.stagger()
	var other_raft := _raft(Vector3(30.0, 0.0, 0.0), 6.0)
	var turned := _enemy(&"basher", other_raft, Vector3.UP)
	turned.face_toward(turned.global_position + Vector3.RIGHT * 3.0, 10.0)
	turned.push(turned.facing() * 2.0)
	assert_lt(from_front, turned.stagger() * 0.5, "a shove from in front barely moves him")


func test_a_javelin_lobbed_at_a_ball_lands_there_and_chips_it() -> void:
	var veles := _enemy(&"veles", _raft(Vector3(0.0, 0.0, -14.0), 1.2), Vector3.UP)
	var mark := _hero_raft.surface_point(_hero_raft.center() + Vector3(0.0, 2.0, -6.0))
	var javelin := ThrownJavelin.new()
	add_child_autofree(javelin)
	javelin.set_physics_process(false)
	javelin.launch(veles, veles.global_position + Vector3.UP * 1.7, mark, 0.8)
	var radius_before := _hero_raft.radius
	for step in 120:
		javelin.tick(DELTA)
		if javelin.is_queued_for_deletion():
			break
	var hits := _of(JavelinHit)
	assert_eq(hits.size(), 1, "it struck")
	assert_eq((hits[0] as JavelinHit).target, _hero_raft, "the ball")
	assert_lt((hits[0] as JavelinHit).point.distance_to(mark), 1.0, "where it was lobbed")
	assert_lt(_hero_raft.radius, radius_before, "chipped")
	assert_gt(_of(RaftShaken).size(), 0, "and shaken")


func test_a_javelin_at_a_fighter_wounds_him() -> void:
	var veles := _enemy(&"veles", _raft(Vector3(0.0, 0.0, -14.0), 1.2), Vector3.UP)
	var chest := _hero.global_position + _hero.up() * 1.1
	var javelin := ThrownJavelin.new()
	add_child_autofree(javelin)
	javelin.set_physics_process(false)
	javelin.launch(veles, veles.global_position + Vector3.UP * 1.7, chest, 0.8)
	for step in 120:
		javelin.tick(DELTA)
		if javelin.is_queued_for_deletion():
			break
	assert_eq(_of(WoundTaken).size(), 1)


func test_the_veles_throws_from_range_and_keeps_his_distance() -> void:
	var veles := _enemy(&"veles", _raft(Vector3(0.0, 0.0, -14.0), 1.2), Vector3.UP)
	assert_true(veles._can_throw_javelin(10.0), "in range")
	assert_false(veles._can_throw_javelin(veles.archetype.javelin_range + 1.0), "too far")
	assert_false(veles._can_throw_javelin(veles.archetype.reach), "too close: he'd rather be away")
	assert_gt(veles.archetype.engage_gap, EnemyArchetypes.spearman().engage_gap * 2.0, "he hangs back further than the spearman")
	veles._throw_javelin()
	var thrown := 0
	for child in veles.get_parent().get_children():
		thrown += 1 if child is ThrownJavelin else 0
	assert_eq(thrown, 1, "one javelin in the air")
	assert_false(veles._can_throw_javelin(10.0), "and the next has to wait")
