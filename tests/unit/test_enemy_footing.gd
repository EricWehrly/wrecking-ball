extends GutTest
## The clip that failed (2026-11-12): an enemy works his raft up against the hero's raft, the rafts
## press and roll, and he's carried down to the waterline at the join and goes in. Same-size rafts,
## both drifting, every archetype, for long enough to settle. He must stay up on his raft and keep
## looking at the hero.

const DELTA := 1.0 / 60.0
const SECONDS := 15.0
## The hero's raft, as in the sandbox; each enemy's raft is sized from its reach.
const RADIUS := RaftSandbox.RAFT_RADIUS

var _outs := 0


func before_each() -> void:
	_outs = 0
	EventBus.subscribe(EnemyOut, _on_enemy_out)


func after_each() -> void:
	EventBus.unsubscribe(EnemyOut, _on_enemy_out)


func _on_enemy_out(_event: EnemyOut) -> void:
	_outs += 1


func _raft(at: Vector3) -> RaftFrame:
	var raft := RaftFrame.new()
	raft.radius = RADIUS
	add_child_autofree(raft)
	raft.set_physics_process(false)
	raft.float_at(at)
	return raft


## Lowest up.y on his raft, and the share of standing ticks spent facing the hero. Everything is
## freed before returning, so one archetype's run can't bump into the next.
func _press_in(id: StringName, start_gap: float) -> Vector2:
	var stage := Node3D.new()
	add_child(stage)
	var hero_raft := _staged_raft(stage, Vector3.ZERO)
	var hero := RaftWalker.new()
	stage.add_child(hero)
	hero.place_on(hero_raft, Vector3.UP, Vector3.FORWARD)
	var enemy_radius := EnemyArchetypes.by_id(id).raft_radius()
	var enemy_raft := _staged_raft(stage, Vector3(RADIUS + enemy_radius + start_gap, 0.0, 0.0), enemy_radius)
	var enemy := RaftEnemy.new()
	enemy.setup(EnemyArchetypes.by_id(id), enemy_raft, hero, 5)
	stage.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.place_on(enemy_raft, Vector3.UP, Vector3.LEFT)
	var lowest := INF
	var standing := 0
	var looking := 0
	for step in int(SECONDS / DELTA):
		hero_raft.drift(DELTA)
		enemy_raft.drift(DELTA)
		hero.walk(Vector3.ZERO, DELTA)
		enemy.think(DELTA)
		if enemy.is_out():
			break
		if enemy.airborne:
			continue
		lowest = minf(lowest, enemy.up().y)
		standing += 1
		var toward := RaftFrame.tangent(hero.global_position - enemy.global_position, enemy.up())
		if enemy.facing().dot(toward) > 0.7:
			looking += 1
	assert_false(enemy.is_out(), "%s went in the water" % id)
	remove_child(stage)
	stage.free()
	return Vector2(lowest, float(looking) / maxf(float(standing), 1.0))


func test_every_archetype_keeps_its_footing_pressed_against_the_hero() -> void:
	for archetype in EnemyArchetypes.all():
		var result := _press_in(archetype.id, 3.0)
		assert_gt(result.x, archetype.hold_up - RaftEnemy.FOOTING_MARGIN - 0.05, "%s stayed up on his raft (lowest up.y %.2f)" % [archetype.id, result.x])
		assert_gt(result.y, 0.8, "%s kept looking at the hero (%.0f%% of the time)" % [archetype.id, result.y * 100.0])
	assert_eq(_outs, 0)


func test_every_raft_is_two_thirds_of_its_riders_reach_wide() -> void:
	RaftSandbox.args_override = PackedStringArray(["--swing-demo", "--enemies=thug,shieldman,spearman,netter,brute"])
	var scene := (load("res://scenes/levels/raft_sandbox.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	RaftSandbox.args_override = PackedStringArray()
	assert_almost_eq((scene.get(&"raft") as RaftFrame).radius, RaftSandbox.HERO_REACH / 3.0, 1e-4, "the hero's raft is two thirds of her reach wide")
	for enemy: RaftEnemy in scene.get(&"enemies"):
		assert_almost_eq(enemy.home_raft.radius, enemy.archetype.reach / 3.0, 1e-4, "%s's raft is two thirds of his reach wide" % enemy.archetype.id)


## Blows a shieldman lands in `seconds` on a hero standing at `hero_direction` on her raft (a
## same-size raft 0.3 m off). Everything is freed before returning, so calls don't share a scene.
func _blows_on_hero_at(hero_direction: Vector3, seconds: float) -> int:
	var stage := Node3D.new()
	add_child(stage)
	var hero_raft := _staged_raft(stage, Vector3.ZERO)
	var hero := RaftWalker.new()
	stage.add_child(hero)
	hero.place_on(hero_raft, hero_direction, Vector3.RIGHT)
	var shield_radius := EnemyArchetypes.shieldman().raft_radius()
	var enemy_raft := _staged_raft(stage, Vector3(RADIUS + shield_radius + 0.3, 0.0, 0.0), shield_radius)
	var enemy := RaftEnemy.new()
	enemy.setup(EnemyArchetypes.shieldman(), enemy_raft, hero, 5)
	stage.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.place_on(enemy_raft, Vector3.UP, Vector3.LEFT)
	_blows = 0
	EventBus.subscribe(FighterStruck, _on_struck)
	for step in int(seconds / DELTA):
		enemy.think(DELTA)
		hero.place_on(hero_raft, hero_direction, Vector3.RIGHT)
	EventBus.unsubscribe(FighterStruck, _on_struck)
	remove_child(stage)
	stage.free()
	return _blows


func _staged_raft(stage: Node3D, at: Vector3, radius: float = RADIUS) -> RaftFrame:
	var raft := RaftFrame.new()
	raft.radius = radius
	stage.add_child(raft)
	raft.set_physics_process(false)
	raft.float_at(at)
	return raft


var _blows := 0


func _on_struck(_event: FighterStruck) -> void:
	_blows += 1


## With rafts two thirds of a reach wide there's nowhere safe: even the shortest weapon reaches you
## on top of your raft.
func test_no_spot_on_your_raft_is_out_of_reach() -> void:
	assert_gt(_blows_on_hero_at(Vector3.UP, 6.0), 0, "standing on top, a shieldman still reaches you")
