extends GutTest

const FOOTPRINT := 0.04
const VOLUME := 0.004
const GUN_MASS := 0.1


func _surface(count: int) -> GunLoad:
	return GunLoad.compute(count * FOOTPRINT, 0.0, count * GUN_MASS, count, 0)


func _interior(count: int) -> GunLoad:
	return GunLoad.compute(0.0, count * VOLUME, count * GUN_MASS, 0, count)


func test_no_guns_is_the_plain_ball() -> void:
	var plain := _surface(0)
	assert_eq(plain.radius, GunLoad.BASE_RADIUS)
	assert_eq(plain.mass, GunLoad.BASE_MASS)
	assert_almost_eq(plain.drive_scale, 1.0, 0.0001)


func test_few_guns_fit_on_the_base_ball() -> void:
	assert_eq(_surface(10).radius, GunLoad.BASE_RADIUS, "10 guns need less shell area than the base ball has")


func test_surface_guns_grow_the_ball_with_the_square_root_of_their_area() -> void:
	var hundred := _surface(100)
	var four_hundred := _surface(400)
	assert_gt(hundred.radius, GunLoad.BASE_RADIUS)
	assert_almost_eq(four_hundred.radius / hundred.radius, 2.0, 0.01, "4x the guns is 2x the radius")


func test_every_gun_adds_its_mass() -> void:
	assert_almost_eq(_surface(50).mass, GunLoad.BASE_MASS + 50 * GUN_MASS, 0.0001)
	assert_almost_eq(_interior(50).mass, GunLoad.BASE_MASS + 50 * GUN_MASS, 0.0001)


func test_interior_guns_make_a_smaller_denser_ball_than_the_same_count_on_the_surface() -> void:
	var on_surface := _surface(200)
	var inside := _interior(200)
	assert_lt(inside.radius, on_surface.radius)
	assert_gt(inside.density, on_surface.density)
	assert_gt(inside.drive_scale, on_surface.drive_scale)


func test_density_rises_with_gun_count_but_far_less_on_the_surface_than_inside() -> void:
	assert_gt(_surface(400).density, _surface(0).density)
	assert_gt(_interior(400).density, _surface(400).density * 3.0)


func test_drive_scale_stays_within_its_bounds() -> void:
	assert_lte(_interior(400).drive_scale, GunLoad.MAX_DRIVE_SCALE)
	assert_gte(_surface(400).drive_scale, GunLoad.MIN_DRIVE_SCALE)


func test_radius_step_rounds_the_radius_up_to_the_next_step() -> void:
	var exact := _surface(100)
	var stepped := GunLoad.compute(100 * FOOTPRINT, 0.0, 100 * GUN_MASS, 100, 0, 0.05)
	assert_gte(stepped.radius, exact.radius)
	assert_lt(stepped.radius - exact.radius, 0.05)
	var steps := (stepped.radius - GunLoad.BASE_RADIUS) / 0.05
	assert_almost_eq(steps, roundf(steps), 0.001, "a whole number of steps above the base radius")


func test_radius_step_leaves_the_base_ball_alone() -> void:
	assert_eq(GunLoad.compute(0.0, 0.0, 0.0, 0, 0, 0.05).radius, GunLoad.BASE_RADIUS)
