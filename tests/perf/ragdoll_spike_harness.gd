class_name RagdollSpikeHarness
extends Node
## Builds N ragdolls in one of several ways and measures them: physics tick time while settling and at rest, how long
## they take to sleep, shot impulses, a rolling ball through a pile, rotated gravity, spawn cost and a continuous kill
## stream through RagdollBudget. Every scenario returns a flat Dictionary so the driver can write rows.
## See docs/RAGDOLL_SPIKE.md.

const GROUND_SCENE := "res://scenes/environment/ground.tscn"
const BALL_SCENE := "res://scenes/ball/ball.tscn"
const GRAVITY_STRENGTH := 20.0
const SETTLE_TICKS := 120
const MAX_WAIT_TICKS := 420
const REST_TICKS := 120
const PROBE_EVERY := 30
const CHUNK_TICKS := 3
const SPACING := 1.5
const SHOT_SPEED := 25.0
const TUNNEL_Y := -0.3
const EXPLOSION_SPEED := 40.0
const STRETCH_LIMIT := 0.12
const SKIP_ENV_TICKS := 2

var _original_scheme: ControlScheme
var _rng := RandomNumberGenerator.new()


static func options(overrides: Dictionary = {}) -> Dictionary:
	var result := {
		"approach": "rigid",
		"bones": 11,
		"height": 1.2,
		"mass": 5.0,
		"collide": false,
		"linear_damp": 0.1,
		"angular_damp": 1.0,
		"can_sleep": true,
		"joint_style": RagdollConfig.JointStyle.SPEC,
		"gravity_mode": RagdollConfig.GravityMode.ENGINE,
		"continuous": false,
		"freeze": -1,
		"seed": 7,
		"spacing": SPACING,
		"shot_share": 1.0,
	}
	result.merge(overrides, true)
	return result


func begin() -> void:
	_original_scheme = InputManager.current_scheme
	InputManager.current_scheme = _original_scheme.duplicate_scheme()
	Gravity.reset()


func finish() -> void:
	TestInputDriver.key(KEY_W, false)
	InputManager.current_scheme = _original_scheme
	Gravity.reset()


func make_config(opts: Dictionary) -> RagdollConfig:
	var config := RagdollConfig.new()
	config.collide_with_other_ragdolls = opts.collide
	config.linear_damp = opts.linear_damp
	config.angular_damp = opts.angular_damp
	config.can_sleep = opts.can_sleep
	config.joint_style = opts.joint_style
	config.gravity_mode = opts.gravity_mode
	config.continuous_cd = opts.continuous
	return config


# --- world and dolls -------------------------------------------------------------------------------

func build_world(orientation: Basis = Basis.IDENTITY, thin_floor: bool = false) -> Node3D:
	var world := Node3D.new()
	world.transform = Transform3D(orientation, Vector3.ZERO)
	add_child(world)
	if thin_floor:
		var floor_body := StaticBody3D.new()
		var shape_node := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(100, 0.05, 100)
		shape_node.shape = box
		floor_body.add_child(shape_node)
		floor_body.position = Vector3(0, -0.025, 0)
		world.add_child(floor_body)
	else:
		world.add_child(load(GROUND_SCENE).instantiate())
	return world


func free_world(world: Node3D) -> void:
	TestInputDriver.key(KEY_W, false)
	world.queue_free()
	for frame in 4:
		await get_tree().physics_frame


func grid_positions(count: int, drop_min: float = 0.25, drop_max: float = 0.9, spacing: float = SPACING) -> Array[Vector3]:
	_rng.seed = 11
	var columns := ceili(sqrt(float(count)))
	var positions: Array[Vector3] = []
	for index in count:
		var column := index % columns
		var row := index / columns
		var x := (column - (columns - 1) * 0.5) * spacing
		var z := (row - (columns - 1) * 0.5) * spacing
		positions.append(Vector3(x, _rng.randf_range(drop_min, drop_max), z))
	return positions


func pile_positions(count: int, radius: float) -> Array[Vector3]:
	_rng.seed = 13
	var positions: Array[Vector3] = []
	for index in count:
		var angle := _rng.randf() * TAU
		var distance := sqrt(_rng.randf()) * radius
		positions.append(Vector3(cos(angle) * distance, 0.3 + 0.12 * (index % 8), sin(angle) * distance))
	return positions


func spawn_transform(world: Node3D, local_position: Vector3, index: int) -> Transform3D:
	var yaw := Basis(Vector3.UP, fmod(index * 2.399963, TAU))
	return world.global_transform * Transform3D(yaw, local_position)


## Builds `positions.size()` dolls and activates them under `world`. Returns {dolls, rids, build_ms, activate_ms,
## bodies, joints}.
func make_dolls(opts: Dictionary, world: Node3D, positions: Array[Vector3]) -> Dictionary:
	var approach: String = opts.approach
	var config := make_config(opts)
	var spec := RagdollSpec.humanoid(opts.bones, opts.height, opts.mass)
	var dolls: Array[Node3D] = []
	var rids: Array[RID] = []
	var joints := 0
	var started := Time.get_ticks_usec()
	for index in positions.size():
		match approach:
			"skeleton":
				dolls.append(SkeletonRagdoll.create(spec, config))
			"alive", "alive_body":
				dolls.append(_make_alive(approach == "alive_body"))
			_:
				dolls.append(RagdollRig.create(spec, config))
	var build_ms := (Time.get_ticks_usec() - started) / 1000.0
	started = Time.get_ticks_usec()
	for index in positions.size():
		var at := spawn_transform(world, positions[index], index)
		var doll := dolls[index]
		if doll is RagdollRig:
			(doll as RagdollRig).activate(world, at)
			joints += (doll as RagdollRig).joint_count()
			for limb in (doll as RagdollRig).bodies:
				rids.append(limb.get_rid())
		elif doll is SkeletonRagdoll:
			(doll as SkeletonRagdoll).activate(world, at)
			joints += (doll as SkeletonRagdoll).joint_total
			for limb in (doll as SkeletonRagdoll).bones:
				rids.append(limb.get_rid())
		else:
			world.add_child(doll)
			doll.global_transform = at
			if doll is AnimatableBody3D:
				rids.append((doll as AnimatableBody3D).get_rid())
	var activate_ms := (Time.get_ticks_usec() - started) / 1000.0
	return {
		"dolls": dolls, "rids": rids, "build_ms": build_ms, "activate_ms": activate_ms,
		"bodies": rids.size(), "joints": joints,
	}


func _make_alive(with_body: bool) -> Node3D:
	var mesh := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.25
	capsule.height = 1.2
	capsule.radial_segments = 8
	capsule.rings = 2
	mesh.mesh = capsule
	if not with_body:
		var holder := Node3D.new()
		holder.add_child(mesh)
		return holder
	var body := AnimatableBody3D.new()
	var shape_node := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.25
	shape.height = 1.2
	shape_node.shape = shape
	body.add_child(shape_node)
	body.add_child(mesh)
	body.collision_layer = RagdollConfig.RAGDOLL_LAYER
	body.collision_mask = 0
	return body


func free_dolls(dolls: Array) -> void:
	for doll in dolls:
		if is_instance_valid(doll):
			doll.free()


# --- measuring helpers -----------------------------------------------------------------------------

## Appends the wall time of each of `count` physics frames to `into`.
func timed_ticks(count: int, into: Array[float]) -> void:
	var last := Time.get_ticks_usec()
	for tick in count:
		await get_tree().physics_frame
		var now := Time.get_ticks_usec()
		into.append((now - last) / 1000.0)
		last = now


func plain_ticks(count: int) -> void:
	for tick in count:
		await get_tree().physics_frame


func probe(rids: Array[RID], to_local: Transform3D) -> Dictionary:
	var asleep := 0
	var max_speed := 0.0
	var min_y := INF
	var max_y := -INF
	var awake_speed := 0.0
	var tunnelled := 0
	var invalid := 0
	for rid in rids:
		var sleeping: bool = PhysicsServer3D.body_get_state(rid, PhysicsServer3D.BODY_STATE_SLEEPING)
		var body_transform: Transform3D = PhysicsServer3D.body_get_state(rid, PhysicsServer3D.BODY_STATE_TRANSFORM)
		var velocity: Vector3 = PhysicsServer3D.body_get_state(rid, PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)
		var origin := to_local * body_transform.origin
		if is_nan(origin.y) or is_inf(origin.y) or is_nan(velocity.x):
			invalid += 1
			continue
		if sleeping:
			asleep += 1
		else:
			awake_speed += velocity.length()
		max_speed = maxf(max_speed, velocity.length())
		min_y = minf(min_y, origin.y)
		max_y = maxf(max_y, origin.y)
		if origin.y < TUNNEL_Y:
			tunnelled += 1
	var awake := rids.size() - asleep
	return {
		"asleep": asleep, "awake": awake, "max_speed": max_speed, "min_y": min_y, "max_y": max_y,
		"awake_mean_speed": awake_speed / maxf(awake, 1.0), "tunnelled": tunnelled, "invalid": invalid,
	}


## Largest distance between a limb's origin and where its parent says the joint is, over all rigid-limb dolls.
func joint_stretch(dolls: Array) -> float:
	var worst := 0.0
	for doll in dolls:
		var rig := doll as RagdollRig
		if rig == null:
			continue
		for bone in rig.spec.physical_bones():
			var parent_body := rig.body(bone.parent)
			if parent_body == null:
				continue
			var parent_bone := _bone_named(rig.spec, bone.parent)
			var offset := bone.joint_position - parent_bone.joint_position
			var parent_transform: Transform3D = PhysicsServer3D.body_get_state(parent_body.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM)
			var child_transform: Transform3D = PhysicsServer3D.body_get_state(rig.body(bone.bone_name).get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM)
			worst = maxf(worst, child_transform.origin.distance_to(parent_transform * offset))
	return worst


func _bone_named(spec: RagdollSpec, bone_name: StringName) -> RagdollBoneSpec:
	for bone in spec.bones:
		if bone.bone_name == bone_name:
			return bone
	return null


func percentiles(values: Array[float], prefix: String) -> Dictionary:
	if values.is_empty():
		return {}
	var sorted := values.duplicate()
	sorted.sort()
	return {
		prefix + "_p50": sorted[sorted.size() / 2],
		prefix + "_p95": sorted[int(sorted.size() * 0.95)],
		prefix + "_max": sorted[sorted.size() - 1],
	}


# --- scenarios -------------------------------------------------------------------------------------

## Drop N dolls, time the settle, find when everything sleeps, time the rest. `opts.freeze` (a FreezeMode, or -1)
## freezes every rig after the wait, before the rest window.
func run_settle(opts: Dictionary, count: int) -> Dictionary:
	var world := build_world()
	var made := make_dolls(opts, world, grid_positions(count, 0.25, 0.9, opts.spacing))
	var rids: Array[RID] = made.rids
	var to_local := world.global_transform.affine_inverse()
	await plain_ticks(SKIP_ENV_TICKS)
	var settle: Array[float] = []
	await timed_ticks(SETTLE_TICKS, settle)
	var settling_probe := probe(rids, to_local)
	var stretch := joint_stretch(made.dolls)
	var sleep_tick := -1
	var late_max_speed := 0.0
	var waited := 0
	while waited < MAX_WAIT_TICKS:
		var state := probe(rids, to_local)
		late_max_speed = maxf(late_max_speed, state.max_speed)
		stretch = maxf(stretch, joint_stretch(made.dolls))
		if state.awake == 0 and rids.size() > 0:
			sleep_tick = SETTLE_TICKS + waited
			break
		await plain_ticks(PROBE_EVERY)
		waited += PROBE_EVERY
	var before_freeze := probe(rids, to_local)
	var freeze_ms := 0.0
	if opts.freeze >= 0:
		var started := Time.get_ticks_usec()
		for doll in made.dolls:
			(doll as RagdollRig).freeze(opts.freeze)
		freeze_ms = (Time.get_ticks_usec() - started) / 1000.0
		await plain_ticks(SKIP_ENV_TICKS)
	var rest: Array[float] = []
	await timed_ticks(REST_TICKS, rest)
	var result := {
		"bodies": made.bodies, "joints": made.joints, "build_ms": made.build_ms, "activate_ms": made.activate_ms,
		"sleep_s": sleep_tick / 60.0 if sleep_tick >= 0 else -1.0,
		"awake_end": before_freeze.awake, "awake_mean_speed": before_freeze.awake_mean_speed,
		"late_max_speed": late_max_speed, "min_y": settling_probe.min_y, "max_y": settling_probe.max_y,
		"tunnelled": before_freeze.tunnelled, "invalid": before_freeze.invalid, "stretch": stretch,
		"awake_settling": settling_probe.awake, "freeze_ms": freeze_ms,
	}
	result.merge(percentiles(settle, "settle"))
	result.merge(percentiles(rest, "rest"))
	free_dolls(made.dolls)
	await free_world(world)
	return result


## N standing dolls all killed the same tick by a strong random-direction shot. Optional `thin_floor` for tunnelling.
func run_shot(opts: Dictionary, count: int, thin_floor: bool = false, downward: bool = false) -> Dictionary:
	var world := build_world(Basis.IDENTITY, thin_floor)
	var made := make_dolls(opts, world, grid_positions(count, 0.0, 0.02))
	var rids: Array[RID] = made.rids
	var to_local := world.global_transform.affine_inverse()
	await plain_ticks(SKIP_ENV_TICKS)
	_rng.seed = 17
	var shot_started := Time.get_ticks_usec()
	for doll in made.dolls:
		var direction := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.1, 0.8), _rng.randf_range(-1, 1)).normalized()
		if downward:
			direction = Vector3(_rng.randf_range(-0.2, 0.2), -1.0, _rng.randf_range(-0.2, 0.2)).normalized()
		var impulse: Vector3 = direction * SHOT_SPEED * opts.mass
		if doll is RagdollRig:
			(doll as RagdollRig).apply_shot(impulse, &"", opts.shot_share)
		elif doll is SkeletonRagdoll:
			(doll as SkeletonRagdoll).bones[mini(1, (doll as SkeletonRagdoll).bones.size() - 1)].apply_central_impulse(impulse)
	var shot_ms := (Time.get_ticks_usec() - shot_started) / 1000.0
	var ticks: Array[float] = []
	var first_ticks: Array[float] = []
	await timed_ticks(1, first_ticks)
	var worst_speed := 0.0
	var worst_stretch := 0.0
	var lowest := INF
	var highest := -INF
	var elapsed := 0
	while elapsed < 180:
		await timed_ticks(CHUNK_TICKS, ticks)
		elapsed += CHUNK_TICKS
		var state := probe(rids, to_local)
		worst_speed = maxf(worst_speed, state.max_speed)
		lowest = minf(lowest, state.min_y)
		highest = maxf(highest, state.max_y)
		worst_stretch = maxf(worst_stretch, joint_stretch(made.dolls))
	var final_state := probe(rids, to_local)
	var result := {
		"bodies": made.bodies, "shot_ms": shot_ms, "first_tick_ms": first_ticks[0],
		"max_speed": worst_speed, "stretch": worst_stretch, "min_y": lowest, "max_y": highest,
		"tunnelled": final_state.tunnelled, "invalid": final_state.invalid, "awake_end": final_state.awake,
	}
	result.merge(percentiles(ticks, "shot"))
	free_dolls(made.dolls)
	await free_world(world)
	return result


func make_ball(world: Node3D, radius: float, mass: float, local_position: Vector3) -> Ball:
	var ball: Ball = load(BALL_SCENE).instantiate()
	var shape_node: CollisionShape3D = ball.get_node("CollisionShape3D")
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	shape_node.shape = sphere
	ball.get_node("MeshInstance3D").scale = Vector3.ONE * radius / 0.5
	(ball.get_node("GroundRay") as RayCast3D).target_position = Vector3(0, -(radius + 0.1), 0)
	ball.mass = mass
	ball.position = local_position
	world.add_child(ball)
	ball.set_camera_basis(Basis.IDENTITY)
	var frame := GravityFrame.new(Vector3.DOWN, GRAVITY_STRENGTH)
	ball.set_gravity_override(frame, 0.0)
	ball.gravity_state.snap(ball.global_position)
	return ball


## A settled pile of `count` dolls, then a ball driven straight through its middle.
func run_ball_pile(opts: Dictionary, count: int, ball_radius: float, ball_mass: float) -> Dictionary:
	var world := build_world()
	var pile_radius := 0.5 + sqrt(count) * 0.32
	var made := make_dolls(opts, world, pile_positions(count, pile_radius))
	var rids: Array[RID] = made.rids
	var to_local := world.global_transform.affine_inverse()
	await plain_ticks(SKIP_ENV_TICKS)
	var waited := 0
	while waited < 300:
		if probe(rids, to_local).awake == 0:
			break
		await plain_ticks(PROBE_EVERY)
		waited += PROBE_EVERY
	var start_state := probe(rids, to_local)
	var before: Array[Vector3] = _origins(rids)
	var ball := make_ball(world, ball_radius, ball_mass, Vector3(0, ball_radius + 0.05, pile_radius + 6.0))
	await plain_ticks(SKIP_ENV_TICKS)
	TestInputDriver.key(KEY_W, true)
	var ticks: Array[float] = []
	var elapsed := 0
	var peak_awake := 0
	var worst_speed := 0.0
	var worst_stretch := 0.0
	var min_ball_speed := INF
	var entry_speed := -1.0
	while elapsed < 300:
		await timed_ticks(CHUNK_TICKS, ticks)
		elapsed += CHUNK_TICKS
		var state := probe(rids, to_local)
		peak_awake = maxi(peak_awake, state.awake)
		worst_speed = maxf(worst_speed, state.max_speed)
		worst_stretch = maxf(worst_stretch, joint_stretch(made.dolls))
		if absf(ball.global_position.z) < pile_radius + 1.0:
			if entry_speed < 0.0:
				entry_speed = ball.linear_velocity.length()
			min_ball_speed = minf(min_ball_speed, ball.linear_velocity.length())
	var after: Array[Vector3] = _origins(rids)
	var moved := 0.0
	for index in rids.size():
		moved += before[index].distance_to(after[index])
	var final_state := probe(rids, to_local)
	var result := {
		"bodies": made.bodies, "asleep_before": start_state.asleep, "awake_peak": peak_awake,
		"ball_end_z": ball.global_position.z, "ball_end_speed": ball.linear_velocity.length(),
		"ball_entry_speed": entry_speed, "ball_min_speed_in_pile": min_ball_speed if min_ball_speed < INF else -1.0,
		"mean_displacement": moved / maxf(rids.size(), 1.0), "max_speed": worst_speed,
		"stretch": worst_stretch, "tunnelled": final_state.tunnelled, "invalid": final_state.invalid,
		"pile_radius": pile_radius,
	}
	result.merge(percentiles(ticks, "pass"))
	free_dolls(made.dolls)
	await free_world(world)
	return result


func _origins(rids: Array[RID]) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for rid in rids:
		var body_transform: Transform3D = PhysicsServer3D.body_get_state(rid, PhysicsServer3D.BODY_STATE_TRANSFORM)
		result.append(body_transform.origin)
	return result


## Rotated gravity: the world (ground and dolls) is turned by `orientation` and gravity with it. `mode` is a
## RagdollConfig.GravityMode value or -1 for an Area3D that overrides gravity over the whole arena.
func run_gravity(opts: Dictionary, count: int, orientation: Basis, area_mode: bool) -> Dictionary:
	var world := build_world(orientation)
	var down := orientation * Vector3.DOWN
	Gravity.set_channel_frame(&"world", GravityFrame.new(down, GRAVITY_STRENGTH), 0.0)
	if area_mode:
		world.add_child(_gravity_area(down))
	var made := make_dolls(opts, world, grid_positions(count))
	var rids: Array[RID] = made.rids
	var to_local := world.global_transform.affine_inverse()
	await plain_ticks(SKIP_ENV_TICKS)
	var settle: Array[float] = []
	await timed_ticks(SETTLE_TICKS, settle)
	var sleep_tick := -1
	var waited := 0
	while waited < MAX_WAIT_TICKS:
		if probe(rids, to_local).awake == 0:
			sleep_tick = SETTLE_TICKS + waited
			break
		await plain_ticks(PROBE_EVERY)
		waited += PROBE_EVERY
	var state := probe(rids, to_local)
	var rest: Array[float] = []
	await timed_ticks(REST_TICKS, rest)
	var result := {
		"bodies": made.bodies, "sleep_s": sleep_tick / 60.0 if sleep_tick >= 0 else -1.0,
		"awake_end": state.awake, "min_y_local": state.min_y, "max_y_local": state.max_y,
		"tunnelled": state.tunnelled, "max_speed": state.max_speed,
	}
	result.merge(percentiles(settle, "settle"))
	result.merge(percentiles(rest, "rest"))
	free_dolls(made.dolls)
	await free_world(world)
	Gravity.reset()
	return result


func _gravity_area(down: Vector3) -> Area3D:
	var area := Area3D.new()
	var shape_node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 200, 200)
	shape_node.shape = box
	area.add_child(shape_node)
	area.gravity_space_override = Area3D.SPACE_OVERRIDE_REPLACE
	area.gravity_direction = down
	area.gravity = GRAVITY_STRENGTH
	area.collision_layer = 0
	area.collision_mask = RagdollConfig.RAGDOLL_LAYER
	area.monitoring = true
	area.monitorable = false
	return area


## Cost of getting `count` dolls into the scene at once: build from scratch, take from a pool, and return them.
func run_spawn(opts: Dictionary, count: int) -> Dictionary:
	var world := build_world()
	var config := make_config(opts)
	var spec := RagdollSpec.humanoid(opts.bones, opts.height, opts.mass)
	var positions := grid_positions(count, 0.1, 0.1)
	var fresh: Array[RagdollRig] = []
	var started := Time.get_ticks_usec()
	for index in count:
		fresh.append(RagdollRig.create(spec, config))
	var create_ms := (Time.get_ticks_usec() - started) / 1000.0
	started = Time.get_ticks_usec()
	for index in count:
		fresh[index].activate(world, spawn_transform(world, positions[index], index))
	var first_activate_ms := (Time.get_ticks_usec() - started) / 1000.0
	var fresh_tick: Array[float] = []
	await timed_ticks(1, fresh_tick)
	await plain_ticks(10)
	started = Time.get_ticks_usec()
	for rig in fresh:
		rig.release()
	var release_ms := (Time.get_ticks_usec() - started) / 1000.0
	await plain_ticks(2)
	started = Time.get_ticks_usec()
	for index in count:
		fresh[index].activate(world, spawn_transform(world, positions[index], index))
	var reactivate_ms := (Time.get_ticks_usec() - started) / 1000.0
	var pooled_tick: Array[float] = []
	await timed_ticks(1, pooled_tick)
	await plain_ticks(10)
	for rig in fresh:
		rig.release()
	started = Time.get_ticks_usec()
	for rig in fresh:
		rig.free()
	var free_ms := (Time.get_ticks_usec() - started) / 1000.0
	await free_world(world)
	return {
		"count": count, "bodies_each": spec.physical_bones().size(), "create_ms_each": create_ms / count,
		"activate_ms_each": first_activate_ms / count, "reactivate_ms_each": reactivate_ms / count,
		"release_ms_each": release_ms / count, "free_ms_each": free_ms / count,
		"first_tick_fresh_ms": fresh_tick[0], "first_tick_pooled_ms": pooled_tick[0],
	}


## A steady stream of kills through RagdollBudget: `kills_per_second` for `seconds`, measured over the last half.
func run_stream(opts: Dictionary, budget_config: RagdollBudgetConfig, use_pool: bool, kills_per_second: float, seconds: float) -> Dictionary:
	var world := build_world()
	var spec := RagdollSpec.humanoid(opts.bones, opts.height, opts.mass)
	var pool := RagdollPool.new(spec, make_config(opts))
	pool.enabled = use_pool
	var budget := RagdollBudget.create(world, pool, budget_config)
	var total_ticks := int(seconds * 60.0)
	var kill_accumulator := 0.0
	var ticks: Array[float] = []
	var spawn_ms_worst := 0.0
	var spawn_total_ms := 0.0
	var spawns := 0
	_rng.seed = 23
	var last := Time.get_ticks_usec()
	var worst_active_bodies := 0
	for tick in total_ticks:
		kill_accumulator += kills_per_second / 60.0
		var spawn_started := Time.get_ticks_usec()
		while kill_accumulator >= 1.0:
			kill_accumulator -= 1.0
			var position := Vector3(_rng.randf_range(-5, 5), 0.2, _rng.randf_range(-5, 5))
			var direction := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.2, 0.8), _rng.randf_range(-1, 1)).normalized()
			budget.spawn(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), position), direction * SHOT_SPEED * opts.mass)
			spawns += 1
		var spawn_ms := (Time.get_ticks_usec() - spawn_started) / 1000.0
		spawn_total_ms += spawn_ms
		spawn_ms_worst = maxf(spawn_ms_worst, spawn_ms)
		await get_tree().physics_frame
		var now := Time.get_ticks_usec()
		if tick >= total_ticks / 2:
			ticks.append((now - last) / 1000.0)
		last = now
		if tick % 30 == 0:
			worst_active_bodies = maxi(worst_active_bodies, budget.active_count() * spec.physical_bones().size())
	var result := {
		"spawns": spawns, "active_end": budget.active_count(), "frozen_end": budget.frozen_count(),
		"pool_builds": pool.builds, "pool_reuses": pool.reuses, "spawn_ms_worst": spawn_ms_worst,
		"spawn_ms_mean": spawn_total_ms / total_ticks, "active_bodies_peak": worst_active_bodies,
	}
	result.merge(percentiles(ticks, "stream"))
	budget.clear()
	budget.queue_free()
	await free_world(world)
	pool.clear()
	return result
