extends GutTest
## The sandbox fight left alone: every raft sits half in the water, and enemies working their rafts
## up to an idle hero keep their footing (nobody drowns without being hit).

const SCENE := "res://scenes/levels/raft_sandbox.tscn"
const SECONDS := 12.0

var _outs: Array[EnemyOut] = []


func before_each() -> void:
	_outs.clear()
	_out_names.clear()
	_hit_names.clear()
	EventBus.subscribe(EnemyOut, _on_enemy_out)


func after_each() -> void:
	EventBus.unsubscribe(EnemyOut, _on_enemy_out)


func _on_enemy_out(event: EnemyOut) -> void:
	_outs.append(event)
	_out_names.append(String((event.enemy as Node).name))


## The sandbox starts empty: these fights bring the three it used to start with.
func _sandbox() -> Node3D:
	RaftSandbox.args_override = PackedStringArray(["--enemies=thug,shieldman,netter"])
	var scene := (load(SCENE) as PackedScene).instantiate() as Node3D
	add_child_autofree(scene)
	RaftSandbox.args_override = PackedStringArray()
	return scene


func test_every_raft_floats_half_under() -> void:
	var scene := _sandbox()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var rafts := get_tree().get_nodes_in_group(RaftFrame.GROUP)
	assert_gt(rafts.size(), 1, "the hero's raft and the enemies'")
	for node in rafts:
		var raft := node as RaftFrame
		if not raft.rolls:
			continue
		var resting_center := raft.center().y - raft.wave_lift - raft.bob
		var under := (RaftFrame.WATER_LEVEL - (resting_center - raft.radius)) / (raft.radius * 2.0)
		assert_almost_eq(under, RaftFrame.SUBMERGED_SHARE, 0.01, "%s floats half under" % raft.name)
	var hero_raft := scene.get(&"raft") as RaftFrame
	assert_almost_eq(hero_raft.center().y, RaftFrame.float_height(hero_raft.radius), 0.01, "the hero's raft too")


## Boarders tipping the hero's ball can carry his hanging wrecking ball into someone: that's a hit,
## not losing their footing.
func test_enemies_keep_their_footing_against_an_idle_hero() -> void:
	EventBus.subscribe(BallHitFighter, _on_ball_hit)
	var scene := _sandbox()
	var enemies: Array = scene.get(&"enemies")
	assert_gt(enemies.size(), 0)
	var lowest_up := INF
	for frame in int(SECONDS * 60.0):
		await get_tree().physics_frame
		if frame < 120:
			continue
		for node: Variant in enemies:
			if not is_instance_valid(node):
				continue
			var enemy := node as RaftEnemy
			if is_instance_valid(enemy) and not enemy.is_out() and not enemy.airborne:
				lowest_up = minf(lowest_up, enemy.up().y)
	EventBus.unsubscribe(BallHitFighter, _on_ball_hit)
	var unprovoked: Array[String] = []
	for name in _out_names:
		if not _hit_names.has(name):
			unprovoked.append(name)
	assert_eq(unprovoked, [] as Array[String], "nobody walked into the water")
	assert_gt(lowest_up, RaftFrame.waterline_up(), "and nobody was knocked under the waterline (lowest up.y %.2f; bumps between the converging rafts do shove them about)" % lowest_up)


## Enemies only go in when something knocks them: the hero's ball, or a blow on the raft they're
## standing on (another enemy hacking it shakes everyone aboard).
func test_the_swing_demo_knocks_enemies_off_only_by_hitting_them() -> void:
	RaftSandbox.args_override = PackedStringArray(["--swing-demo", "--enemies=thug,shieldman,netter,brute"])
	EventBus.subscribe(BallHitFighter, _on_ball_hit)
	EventBus.subscribe(RaftShaken, _on_raft_shaken)
	var scene := _sandbox()
	_demo_enemies = scene.get(&"enemies")
	var enemies: Array = scene.get(&"enemies")
	for frame in 630:
		await get_tree().physics_frame
		for node: Variant in enemies:
			if not is_instance_valid(node):
				continue
			var enemy := node as RaftEnemy
			if is_instance_valid(enemy) and not enemy.is_out():
				_last_state[enemy.name] = "up.y %.2f, raft speed %.2f" % [enemy.up().y, enemy.home_raft.velocity.length()]
	EventBus.unsubscribe(BallHitFighter, _on_ball_hit)
	EventBus.unsubscribe(RaftShaken, _on_raft_shaken)
	RaftSandbox.args_override = PackedStringArray()
	var unprovoked: Array[String] = []
	for name in _out_names:
		if not _hit_names.has(name):
			unprovoked.append("%s (last: %s)" % [name, _last_state.get(name, "")])
	assert_eq(unprovoked, [] as Array[String], "went in the water without being hit by the ball or shaken off a raft")


var _hit_names := {}
var _out_names: Array[String] = []
var _last_state := {}


func _on_ball_hit(event: BallHitFighter) -> void:
	_hit_names[(event.enemy as Node).name] = true


var _demo_enemies: Array = []


func _on_raft_shaken(event: RaftShaken) -> void:
	for node: Variant in _demo_enemies:
		if is_instance_valid(node) and (node as RaftEnemy).raft == event.raft:
			_hit_names[String((node as Node).name)] = true


var _hero_boarded := false
var _hero_raft: RaftFrame


func _on_landed(event: RaftLanded) -> void:
	if event.boarded and event.raft == _hero_raft and event.walker is RaftEnemy:
		_hero_boarded = true


## A thug boarding the hero's ball slows the world for a moment (her home advantage).
func test_an_enemy_boarding_the_hero_slows_the_world() -> void:
	RaftSandbox.args_override = PackedStringArray(["--swing-demo", "--enemies=thug"])
	EventBus.subscribe(RaftLanded, _on_landed)
	var scene := _sandbox()
	_hero_raft = scene.get(&"raft")
	var slowest := 1.0
	for frame in 480:
		await get_tree().physics_frame
		slowest = minf(slowest, Engine.time_scale)
	EventBus.unsubscribe(RaftLanded, _on_landed)
	RaftSandbox.args_override = PackedStringArray()
	assert_true(_hero_boarded, "the thug boarded her ball")
	assert_almost_eq(slowest, BoardedSlowMotion.WORLD_SCALE, 0.01, "and the world slowed")
