extends GutTest
## The ball's magnet shader seam: setters reach the material, bond wear drives it, the mesh still follows the gun load.

const BALL_SCENE := "res://scenes/ball/ball.tscn"
const MAGNET_SHADER := "res://shaders/ball_magnet.gdshader"

var _arena: CombatFixtures.Arena
var _visual: BallVisual


func before_each() -> void:
	_arena = CombatFixtures.arena(self)
	_visual = _arena.ball.get_node("MeshInstance3D") as BallVisual


func after_each() -> void:
	EventBus.reset()


func _uniform(uniform_name: String) -> float:
	return _visual.get_instance_shader_parameter(uniform_name)


func test_the_ball_body_uses_the_magnet_shader() -> void:
	assert_not_null(_visual, "the body mesh carries the visual script")
	var material := _visual.get_surface_override_material(0) as ShaderMaterial
	assert_not_null(material)
	assert_eq(material.shader.resource_path, MAGNET_SHADER)


func test_two_balls_do_not_share_one_material() -> void:
	var other: Ball = load(BALL_SCENE).instantiate()
	add_child_autofree(other)
	var other_visual := other.get_node("MeshInstance3D") as BallVisual
	other_visual.set_warning(1.0)
	assert_eq(_uniform("warning"), 0.0)


func test_setters_clamp_and_reach_the_shader() -> void:
	_visual.set_field_strength(0.4)
	_visual.set_warning(2.0)
	assert_almost_eq(_uniform("field_strength"), 0.4, 0.0001)
	assert_almost_eq(_uniform("warning"), 1.0, 0.0001)
	_visual.set_field_strength(-1.0)
	assert_eq(_uniform("field_strength"), 0.0)


func test_a_flash_lights_the_pulse_then_fades_out() -> void:
	_visual.flash()
	_visual._process(0.1)
	assert_gt(_uniform("pulse"), 0.5)
	_visual._process(2.0)
	assert_eq(_uniform("pulse"), 0.0)


func test_weakened_bonds_dim_the_field_and_shift_it_toward_red() -> void:
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	_visual._process(0.0)
	assert_eq(_uniform("field_strength"), 1.0)
	assert_eq(_uniform("warning"), 0.0)
	_arena.combat.strike(Vector3.RIGHT * 5.0, 3.0)
	_visual._process(0.0)
	assert_lt(_uniform("field_strength"), 1.0)
	assert_almost_eq(_uniform("warning"), 1.0 - _uniform("field_strength"), 0.0001)
	assert_almost_eq(_uniform("field_strength"), _arena.combat.bond_ratio(), 0.0001)


func test_restored_bonds_bring_the_glow_back() -> void:
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	_arena.combat.strike(Vector3.RIGHT * 5.0, 3.0)
	_visual._process(0.0)
	_arena.combat.bonds.restore_all()
	_visual._process(0.0)
	assert_eq(_uniform("field_strength"), 1.0)
	assert_eq(_uniform("warning"), 0.0)


func test_an_unarmed_ball_reads_as_full_strength() -> void:
	assert_eq(_arena.combat.bond_ratio(), 1.0)


func test_attaching_a_gun_flashes_the_ball() -> void:
	CombatFixtures.gun_facing(_arena, Vector3.UP)
	assert_gt(_visual.pulse, 0.0)


func test_the_mesh_scale_still_follows_the_gun_load_radius() -> void:
	_arena.rig.fill_evenly(100)
	var expected := _arena.rig.shell_radius() / GunLoad.BASE_RADIUS
	assert_gt(expected, 1.0, "100 guns need a bigger core")
	assert_almost_eq(_visual.scale.x, expected, 0.0001)
	assert_not_null(_visual.get_surface_override_material(0), "the material survives resizing")


func test_set_squash_clamps_and_reaches_the_shader() -> void:
	_visual.set_squash(0.5, Vector3.RIGHT)
	assert_almost_eq(_uniform("squash"), 0.5, 0.0001)
	assert_eq(_visual.get_instance_shader_parameter("squash_axis"), Vector3.RIGHT)
	_visual.set_squash(3.0)
	assert_eq(_uniform("squash"), 1.0)


func test_a_kick_squashes_then_rings_back_to_rest() -> void:
	_visual.kick(1.0)
	assert_true(_visual.is_springing())
	var peak := 0.0
	for _step in 30:
		_visual._process(1.0 / 60.0)
		peak = maxf(peak, _visual.squash)
	assert_gt(peak, 0.2, "a landing flattens the ball first")
	assert_gt(_uniform("wobble_amount"), 0.0, "and ripples the surface")
	for _step in 600:
		_visual._process(1.0 / 60.0)
	assert_false(_visual.is_springing())
	assert_eq(_uniform("squash"), 0.0)
	assert_eq(_uniform("wobble_amount"), 0.0)


func test_a_negative_kick_stretches_first() -> void:
	_visual.kick(-1.0)
	var lowest := 0.0
	for _step in 30:
		_visual._process(1.0 / 60.0)
		lowest = minf(lowest, _visual.squash)
	assert_lt(lowest, -0.2)
