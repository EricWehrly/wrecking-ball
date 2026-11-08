class_name GunLoad
extends RefCounted
## How a set of guns changes the ball: radius, mass and density. Pure arithmetic, no nodes, so the size/density
## tradeoff can be tuned and tested on its own.
##
## Surface guns sit on a shell and are limited by area (SHELL_PACKING of the shell can be gun footprint). Interior guns
## are packed into the core and are limited by volume (INTERIOR_PACKING). The ball is as big as the larger demand.
## Surface-heavy is big and light; interior-heavy is small and dense.

const BASE_RADIUS := 0.5
const BASE_MASS := 1.0
const SHELL_PACKING := 0.5
const INTERIOR_PACKING := 0.6
const REFERENCE_DENSITY := BASE_MASS / (4.0 / 3.0 * PI * BASE_RADIUS * BASE_RADIUS * BASE_RADIUS)
const MIN_DRIVE_SCALE := 0.5
const MAX_DRIVE_SCALE := 2.0

var radius: float = BASE_RADIUS
var mass: float = BASE_MASS
var density: float = REFERENCE_DENSITY
var surface_count: int = 0
var interior_count: int = 0
## Density relative to the unarmed ball, clamped. Not yet applied to the ball's drive: see docs/GUN_SPIKE.md.
var drive_scale: float = 1.0


static func compute(
	surface_footprint_total: float,
	interior_volume_total: float,
	guns_mass_total: float,
	p_surface_count: int,
	p_interior_count: int,
	radius_step: float = 0.0,
) -> GunLoad:
	var result := GunLoad.new()
	var base_volume := 4.0 / 3.0 * PI * pow(BASE_RADIUS, 3.0)
	var core_radius := cbrt_radius(base_volume + interior_volume_total / INTERIOR_PACKING)
	var shell_radius := sqrt(surface_footprint_total / SHELL_PACKING / (4.0 * PI))
	result.radius = maxf(core_radius, shell_radius)
	if radius_step > 0.0 and result.radius > BASE_RADIUS:
		result.radius = BASE_RADIUS + ceilf((result.radius - BASE_RADIUS) / radius_step - 0.0001) * radius_step
	result.mass = BASE_MASS + guns_mass_total
	result.density = result.mass / (4.0 / 3.0 * PI * pow(result.radius, 3.0))
	result.drive_scale = clampf(result.density / REFERENCE_DENSITY, MIN_DRIVE_SCALE, MAX_DRIVE_SCALE)
	result.surface_count = p_surface_count
	result.interior_count = p_interior_count
	return result


static func cbrt_radius(volume: float) -> float:
	return pow(volume * 3.0 / (4.0 * PI), 1.0 / 3.0)
