extends GutTest
## Waves: a gentle swell, and fronts that run across the arena from the wave machine. Rafts ride
## them up and down and get pushed along, riders are jolted by a front's rise, the water line
## follows the waves, and the shader is fed the same numbers.

const DELTA := 1.0 / 60.0

var _waves: WaterWaves


func before_each() -> void:
	_waves = WaterWaves.new()
	_waves.water_material = (load("res://resources/environment/water_material.tres") as ShaderMaterial).duplicate()
	add_child_autofree(_waves)
	_waves.set_physics_process(false)


func _raft(at: Vector3) -> RaftFrame:
	var raft := RaftFrame.new()
	raft.radius = 1.5
	add_child_autofree(raft)
	raft.set_physics_process(false)
	raft.float_at(at)
	return raft


func test_the_swell_is_gentle_and_moves() -> void:
	var spot := Vector3(3.0, 0.0, -2.0)
	var first := _waves.height_at(spot)
	var highest := 0.0
	for step in 120:
		_waves.advance(DELTA)
		highest = maxf(highest, absf(_waves.height_at(spot)))
	assert_lt(highest, 0.2, "a swell, not a storm")
	assert_ne(_waves.height_at(spot), first, "and it moves")


func test_a_front_runs_across_from_where_it_started() -> void:
	_waves.add_front(Vector3(-20.0, 0.0, 0.0), Vector3.RIGHT)
	var seconds := 2.0
	for step in int(seconds / DELTA):
		_waves.advance(DELTA)
	var crest := -20.0 + WaterWaves.FRONT_SPEED * seconds
	assert_gt(_waves.height_at(Vector3(crest, 0.0, 0.0)), 0.5, "the crest is where it should have got to")
	assert_lt(absf(_waves.height_at(Vector3(crest - 10.0, 0.0, 0.0))), 0.2, "and the water behind it has settled")
	assert_lt(absf(_waves.height_at(Vector3(-24.0, 0.0, 0.0))), 0.2, "nothing behind the wall")


func test_a_raft_rides_a_front_up_and_down_and_is_pushed_along() -> void:
	var raft := _raft(Vector3(0.0, 0.0, 0.0))
	var rider := RaftWalker.new()
	add_child_autofree(rider)
	rider.place_on(raft, Vector3.UP, Vector3.FORWARD)
	var rest := raft.center().y
	_waves.add_front(Vector3(-12.0, 0.0, 0.0), Vector3.RIGHT)
	var highest := rest
	var jolted := false
	for step in int(4.0 / DELTA):
		_waves.advance(DELTA)
		raft.drift(DELTA)
		rider.walk(Vector3.ZERO, DELTA)
		highest = maxf(highest, raft.center().y)
		jolted = jolted or rider.stagger() > 0.0
	assert_gt(highest, rest + 0.4, "lifted by the front")
	for step in int(4.0 / DELTA):
		_waves.advance(DELTA)
		raft.drift(DELTA)
	assert_almost_eq(raft.center().y, rest + _waves.height_at(raft.center()), 0.1, "and set back down on the water")
	assert_gt(raft.center().x, 0.3, "pushed along the way the wave ran")
	assert_true(jolted, "its rider was jolted by the rise")


func test_the_water_line_follows_the_waves() -> void:
	var raft := _raft(Vector3(30.0, 0.0, 0.0))
	var wader := RaftWalker.new()
	add_child_autofree(wader)
	wader.place_on(raft, Vector3.UP, Vector3.FORWARD)
	wader.global_position = Vector3(0.0, RaftFrame.WATER_LEVEL + 0.3, 0.0)
	wader.walk(Vector3.ZERO, DELTA)
	assert_false(wader.is_in_water(), "dry above still water")
	_waves.add_front(Vector3(-0.1, 0.0, 0.0), Vector3.RIGHT)
	wader.global_position = Vector3(0.0, RaftFrame.WATER_LEVEL + 0.3, 0.0)
	wader._touch_water()
	assert_true(wader.is_in_water(), "a crest washes over the same spot")


func test_the_shader_gets_the_same_waves() -> void:
	_waves.add_front(Vector3.ZERO, Vector3.FORWARD)
	_waves.advance(0.5)
	var material := _waves.water_material
	assert_almost_eq(float(material.get_shader_parameter(&"wave_time")), _waves.time, 1e-5)
	var fronts_b: PackedVector4Array = material.get_shader_parameter(&"fronts_b")
	assert_almost_eq(fronts_b[0].y, WaterWaves.FRONT_HEIGHT, 1e-5, "the front's height")


func test_the_wave_machine_is_dormant_until_set_off_then_resets() -> void:
	var machine := WaveMachine.new()
	add_child_autofree(machine)
	machine.set_physics_process(false)
	assert_true(machine.armed)
	assert_eq(_waves.front_count(), 0, "nothing until it's set off")
	assert_true(machine.trigger())
	assert_eq(_waves.front_count(), 1, "a front is on its way")
	assert_false(machine.trigger(), "not again until it resets")
	for step in int((WaveMachine.RESET_SECONDS + 0.1) / DELTA):
		machine._physics_process(DELTA)
	assert_true(machine.armed, "re-armed")
	var toward_middle := (Vector3.ZERO - machine.global_position)
	toward_middle.y = 0.0
	assert_gt(machine.inward().dot(toward_middle.normalized()), 0.9, "it sends the wave into the arena")


## The wave machine sits on the wall, 45 m out: its wave must still matter when it reaches the middle.
func test_a_front_from_the_wall_still_matters_in_the_middle() -> void:
	var wall := Vector3(-45.0, 0.0, 0.0)
	_waves.add_front(wall, Vector3.RIGHT)
	var peak := 0.0
	for step in int(9.0 / DELTA):
		_waves.advance(DELTA)
		peak = maxf(peak, _waves.height_at(Vector3.ZERO))
	assert_gt(peak, WaterWaves.FRONT_HEIGHT * 0.5, "over half its height when it reaches the middle (%.2f m)" % peak)
