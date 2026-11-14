extends GutTest
## The hero leans with a hard-swinging ball: past a threshold of chain pull her body tips toward
## it about her feet (she doesn't move), up to a limit, and eases back when it slows. The camera's
## focus shifts a little the same way, sideways only.

const DELTA := 1.0 / 60.0

var _raft: RaftFrame
var _hero: RaftWalker
var _rig: WreckingRig
var _model: Node3D
var _body: BodyLean


func before_each() -> void:
	_raft = RaftFrame.new()
	_raft.radius = 1.9
	add_child_autofree(_raft)
	_raft.set_physics_process(false)
	_raft.float_at(Vector3.ZERO)
	_hero = RaftWalker.new()
	add_child_autofree(_hero)
	_hero.set_physics_process(false)
	_hero.place_on(_raft, Vector3.UP, Vector3.FORWARD)
	_rig = WreckingRig.new()
	add_child_autofree(_rig)
	_rig.set_physics_process(false)
	_rig.attach(_hero)
	_model = Node3D.new()
	_model.name = "Character"
	_model.rotation.y = PI
	_hero.add_child(_model)
	_body = BodyLean.attach(_hero, _rig, _model)
	_body.set_physics_process(false)


func _whirl(seconds: float, speed: float) -> void:
	var hand := _rig.hand_position()
	for step in int(seconds / DELTA):
		_rig.sim.ball_position = hand + _hero.right() * 2.0
		_rig.sim.ball_velocity = _hero.facing() * speed
		_body.tick(DELTA)


func _hold_still(seconds: float) -> void:
	for step in int(seconds / DELTA):
		_rig.sim.ball_position = _rig.hand_position() - _hero.up() * 1.4
		_rig.sim.ball_velocity = Vector3.ZERO
		_body.tick(DELTA)


func test_a_hanging_ball_doesnt_lean_her() -> void:
	_hold_still(1.0)
	assert_lt(_body.lean.length(), 0.02)
	assert_almost_eq(_model.global_basis.y.dot(_hero.up()), 1.0, 1e-3)


func test_a_gentle_swing_doesnt_either() -> void:
	_whirl(1.0, 3.0)
	assert_lt(_body.lean.length(), 0.02, "below the threshold")


func test_a_hard_whirl_leans_her_toward_the_ball_and_her_feet_stay() -> void:
	var feet := _hero.global_position
	_whirl(1.5, 16.0)
	var model_up := _model.global_basis.y.normalized()
	assert_gt(model_up.dot(_hero.right()), sin(deg_to_rad(8.0)), "tipped toward the ball")
	assert_lte(model_up.angle_to(_hero.up()), BodyLean.MAX_LEAN + 1e-3, "but only so far")
	assert_eq(_hero.global_position, feet, "she stays where she stands")
	var focus := _hero.focus_offset
	assert_almost_eq(focus.dot(_hero.up()), 0.0, 1e-4, "the camera shifts sideways only")
	assert_gt(focus.dot(_hero.right()), 0.1, "toward the ball")
	assert_lte(focus.length(), BodyLean.CAMERA_SHIFT + 1e-4, "a little")


func test_she_straightens_when_it_slows() -> void:
	_whirl(1.5, 16.0)
	_hold_still(1.5)
	assert_lt(_body.lean.length(), 0.05)
	assert_lt(_hero.focus_offset.length(), 0.03)
