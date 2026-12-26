extends GutTest
## Left click or RT just before an enemy's blow parries it, in the running sandbox.

const SCENE := "res://scenes/levels/raft_sandbox.tscn"

var _arena: RaftSandbox
var _enemy: RaftEnemy


func before_each() -> void:
	_arena = (load(SCENE) as PackedScene).instantiate() as RaftSandbox
	add_child_autofree(_arena)
	_enemy = _arena.spawn_set(0, false)[0]
	_enemy.set_physics_process(false)
	var walker := _arena.walker
	_enemy.place_on(walker.raft, walker.up() + walker.facing() * 0.25, -walker.facing())
	await _physics_frames(2)


func after_each() -> void:
	TestInputDriver.release_all()
	InterfaceStack.reset()
	await _physics_frames(2)


func _physics_frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
		await get_tree().process_frame


func _wind_up(seconds_left: float) -> void:
	_enemy.state = RaftEnemy.State.WINDUP
	_enemy._timer = seconds_left


func _guard() -> HeroGuard:
	return _arena.walker.guard as HeroGuard


func test_left_click_as_a_blow_is_coming_parries() -> void:
	_wind_up(0.1)
	assert_true(_enemy.is_strike_imminent(_arena.walker), "staged within reach")
	TestInputDriver.mouse_button(MOUSE_BUTTON_LEFT, true)
	await _physics_frames(3)
	assert_true(_guard().is_parrying())
	assert_false(_arena.rig.sim.is_spinning())


func test_right_trigger_parries_too() -> void:
	_wind_up(0.1)
	TestInputDriver.axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _physics_frames(3)
	assert_true(_guard().is_parrying())


func test_left_click_with_no_blow_coming_spins_up() -> void:
	TestInputDriver.mouse_button(MOUSE_BUTTON_LEFT, true)
	await _physics_frames(3)
	assert_false(_guard().is_parrying())
	assert_true(_arena.rig.sim.is_spinning())
