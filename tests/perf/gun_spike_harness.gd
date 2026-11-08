class_name GunSpikeHarness
extends Node
## Builds a ball with N guns in one of the GunRig modes and measures it: physics tick time while driving, how it rolls,
## whether it climbs the ramp slopes, and whether rotated gravity changes the result. Every scenario returns a flat
## Dictionary so the driver can write rows. See docs/GUN_SPIKE.md.

const GUN_BALL_SCENE := "res://scenes/guns/gun_ball.tscn"
const GROUND_SCENE := "res://scenes/environment/ground.tscn"
const GRAVITY_STRENGTH := 20.0
const WARMUP_TICKS := 60
const MEASURE_TICKS := 240
const CLIMB_TICKS := 360
const REST_TICKS := 120
const DRIVE_TICKS := 90
const SETTLE_FRAMES := 5
const RAMP_BACK_LENGTH := 8.0
const RAMP_HEIGHT_IN_RADII := 6.0

var _original_scheme: ControlScheme


func begin() -> void:
	_original_scheme = InputManager.current_scheme
	InputManager.current_scheme = _original_scheme.duplicate_scheme()
	Gravity.reset()


func finish() -> void:
	TestInputDriver.key(KEY_W, false)
	InputManager.current_scheme = _original_scheme
	Gravity.reset()


func mode_name(mode: GunRig.Mode) -> String:
	return GunRig.Mode.keys()[mode]


## Radius of the ball's outer envelope with `count` guns of the default spec, before building anything.
func expected_outer_radius(count: int) -> float:
	var spec := GunSpec.new()
	var load_result := GunLoad.compute(count * spec.footprint_area(), 0.0, count * spec.mass, count, 0)
	return load_result.radius + (spec.size.y if count > 0 else 0.0)


func build_world(orientation: Basis = Basis.IDENTITY) -> Node3D:
	var world := Node3D.new()
	world.transform = Transform3D(orientation, Vector3.ZERO)
	add_child(world)
	world.add_child(load(GROUND_SCENE).instantiate())
	return world


func add_ball(world: Node3D, mode: GunRig.Mode, count: int, local_position: Vector3, orientation: Basis = Basis.IDENTITY) -> Ball:
	var ball: Ball = load(GUN_BALL_SCENE).instantiate()
	ball.position = local_position
	world.add_child(ball)
	var rig: GunRig = ball.get_node("GunRig")
	rig.mode = mode
	rig.fill_evenly(count)
	ball.set_camera_basis(orientation)
	var frame := GravityFrame.new(orientation * Vector3.DOWN, GRAVITY_STRENGTH)
	ball.set_gravity_override(frame, 0.0)
	ball.gravity_state.snap(ball.global_position)
	return ball


func add_ramp(world: Node3D, angle_degrees: float, height: float) -> void:
	var run := height / tan(deg_to_rad(angle_degrees))
	var profile: Array[Vector2] = [
		Vector2(0.0, 0.0), Vector2(-run, height), Vector2(-run - RAMP_BACK_LENGTH, height),
		Vector2(-run - RAMP_BACK_LENGTH, -0.3), Vector2(0.0, -0.3),
	]
	var points := PackedVector3Array()
	for side in [-10.0, 10.0]:
		for point in profile:
			points.append(Vector3(side, point.y, point.x))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var body := StaticBody3D.new()
	var shape_node := CollisionShape3D.new()
	shape_node.shape = shape
	body.add_child(shape_node)
	world.add_child(body)


func free_world(world: Node3D) -> void:
	TestInputDriver.key(KEY_W, false)
	world.queue_free()
	for frame in SETTLE_FRAMES:
		await get_tree().physics_frame


func run_drive(mode: GunRig.Mode, count: int) -> Dictionary:
	var world := build_world()
	var outer := expected_outer_radius(count)
	var ball := add_ball(world, mode, count, Vector3(0, outer + 0.05, 0))
	TestInputDriver.key(KEY_W, true)
	for tick in WARMUP_TICKS:
		await get_tree().physics_frame
	var start := ball.global_position
	var tick_ms: Array[float] = []
	var last_usec := Time.get_ticks_usec()
	var heights: Array[float] = []
	var grounded_ticks := 0
	for tick in MEASURE_TICKS:
		await get_tree().physics_frame
		var now_usec := Time.get_ticks_usec()
		tick_ms.append((now_usec - last_usec) / 1000.0)
		last_usec = now_usec
		heights.append(ball.global_position.y)
		grounded_ticks += 1 if ball.is_grounded else 0
	var end := ball.global_position
	var result := {
		"distance": start.z - end.z,
		"lateral": absf(end.x - start.x),
		"speed_end": ball.current_speed,
		"y_std": _std_dev(heights),
		"grounded_fraction": grounded_ticks / float(MEASURE_TICKS),
		"radius": ball.get_node("GunRig").current_load.radius,
		"mass": ball.mass,
	}
	result.merge(_percentiles(tick_ms))
	await free_world(world)
	return result


func run_climb(mode: GunRig.Mode, count: int, angle_degrees: float) -> Dictionary:
	var world := build_world()
	var outer := expected_outer_radius(count)
	var ramp_height := RAMP_HEIGHT_IN_RADII * outer
	add_ramp(world, angle_degrees, ramp_height)
	var ball := add_ball(world, mode, count, Vector3(0, outer + 0.05, 5.0 + 3.0 * outer))
	await get_tree().physics_frame
	var max_height := 0.0
	TestInputDriver.key(KEY_W, true)
	for tick in CLIMB_TICKS:
		await get_tree().physics_frame
		max_height = maxf(max_height, ball.global_position.y)
	var radius: float = ball.get_node("GunRig").current_load.radius
	var result := {
		"climbed": max_height > ramp_height + 0.7 * radius,
		"peak_over_ramp": (max_height - radius) / ramp_height,
	}
	await free_world(world)
	return result


func gravity_orientations() -> Array[Basis]:
	return [
		Basis.IDENTITY,
		Basis(Vector3.RIGHT, deg_to_rad(90.0)),
		Basis(Vector3(1, 1, 1).normalized(), deg_to_rad(120.0)),
	]


## For each gravity orientation: where the ball rests, whether it sleeps, and how far it drives. The result holds the
## worst spread against the first (unrotated) orientation.
func run_gravity(mode: GunRig.Mode, count: int) -> Dictionary:
	var outer := expected_outer_radius(count)
	var rest_heights: Array[float] = []
	var travelled: Array[float] = []
	var creeps: Array[float] = []
	var slept := 0
	for orientation in gravity_orientations():
		var world := build_world(orientation)
		var ball := add_ball(world, mode, count, Vector3(0, outer + 0.05, 0), orientation)
		for tick in REST_TICKS:
			await get_tree().physics_frame
		var resting := world.to_local(ball.global_position)
		rest_heights.append(resting.y)
		creeps.append(Vector2(resting.x, resting.z).length())
		slept += 1 if ball.sleeping else 0
		TestInputDriver.key(KEY_W, true)
		for tick in DRIVE_TICKS:
			await get_tree().physics_frame
		travelled.append(-world.to_local(ball.global_position).z + resting.z)
		await free_world(world)
	var travel_spread := 0.0
	var rest_spread := 0.0
	for index in range(1, travelled.size()):
		travel_spread = maxf(travel_spread, absf(travelled[index] - travelled[0]) / maxf(absf(travelled[0]), 0.001))
		rest_spread = maxf(rest_spread, absf(rest_heights[index] - rest_heights[0]))
	return {
		"rest_height": rest_heights[0],
		"rest_height_spread": rest_spread,
		"max_creep": creeps.max(),
		"slept_of_3": slept,
		"travel_identity": travelled[0],
		"travel_spread_fraction": travel_spread,
	}


## Wall time to build N guns in one go, and to add one more gun to an existing arrangement.
func run_attach_cost(mode: GunRig.Mode, count: int) -> Dictionary:
	var world := build_world()
	var outer := expected_outer_radius(count)
	var ball: Ball = load(GUN_BALL_SCENE).instantiate()
	ball.position = Vector3(0, outer + 0.05, 0)
	world.add_child(ball)
	var rig: GunRig = ball.get_node("GunRig")
	rig.mode = mode
	var start := Time.get_ticks_usec()
	rig.fill_evenly(maxi(count - 1, 0))
	var fill_ms := (Time.get_ticks_usec() - start) / 1000.0
	await get_tree().physics_frame
	var gun := Gun.new()
	world.add_child(gun)
	start = Time.get_ticks_usec()
	rig.attach_now(gun, -1, true)
	var add_one_ms := (Time.get_ticks_usec() - start) / 1000.0
	await free_world(world)
	return {"fill_ms": fill_ms, "add_one_ms": add_one_ms}


func _percentiles(values: Array[float]) -> Dictionary:
	var sorted := values.duplicate()
	sorted.sort()
	var total := 0.0
	for value in values:
		total += value
	return {
		"ms_p50": sorted[sorted.size() / 2],
		"ms_p95": sorted[int(sorted.size() * 0.95)],
		"ms_max": sorted[sorted.size() - 1],
		"ms_mean": total / values.size(),
	}


func _std_dev(values: Array[float]) -> float:
	var mean := 0.0
	for value in values:
		mean += value
	mean /= values.size()
	var variance := 0.0
	for value in values:
		variance += (value - mean) * (value - mean)
	return sqrt(variance / values.size())
