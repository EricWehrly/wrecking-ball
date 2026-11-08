class_name VfxPreview
extends Node3D
## Look-dev stage for the vfx: raft, water, a stone block and a swinging ball, each effect fired on
## a loop. Env `VFX_PREVIEW_FOCUS` = spray | impact | splash | trail | rattle frames one station
## and fires only that effect; unset shows everything.

const PERIOD := 2.6
const FIRST_FIRE := 0.15
const RAFT_RADIUS := 6.0
const WATER_Y := -3.0
const SPRAY_DIR := Vector3(0.35, 0.55, 0.75)
const IMPACT_POINT := Vector3(13.0, 0.0, 1.55)
const IMPACT_NORMAL := Vector3(-0.25, 0.15, 1.0)
const SPLASH_POINT := Vector3(-11.0, WATER_Y, 5.0)
const TRAIL_CENTRE := Vector3(-5.0, 7.0, 3.0)
const TRAIL_RADIUS := 3.2
const RATTLE_FROM := Vector3(4.0, 9.0, 5.0)
const RATTLE_TO := Vector3(9.0, 7.0, 5.0)

var focus := ""
var _clock := 0.0
var _next_fire := FIRST_FIRE
var _swing_angle := 0.0
var _swing_clock := 0.0

@onready var _camera: Camera3D = $Camera3D
@onready var _ball: MeshInstance3D = $SwingBall


func _ready() -> void:
	Engine.max_fps = 60
	focus = OS.get_environment("VFX_PREVIEW_FOCUS").to_lower()
	_build_stage()
	SwingTrail.attach(_ball)
	_frame_camera()


func _process(delta: float) -> void:
	_clock += delta
	if _clock >= _next_fire:
		_next_fire += PERIOD
		_fire()


func _physics_process(delta: float) -> void:
	_swing_clock += delta
	var speed := lerpf(1.0, 26.0, 0.5 - 0.5 * cos(_swing_clock * 0.9))
	_swing_angle += speed / TRAIL_RADIUS * delta
	var tilt := Basis(Vector3.RIGHT, 0.5)
	_ball.position = TRAIL_CENTRE + tilt * Vector3(cos(_swing_angle), 0.0, sin(_swing_angle)) * TRAIL_RADIUS


func _fire() -> void:
	var spray_point := SPRAY_DIR.normalized() * RAFT_RADIUS
	if _shows("spray"):
		var through := (SPRAY_DIR.normalized() + Vector3(0.35, 0.1, 0.0)).normalized()
		LinkSpray.spawn(self, spray_point, through, Vector3.ZERO, 28)
	if _shows("impact"):
		ImpactFx.spawn(self, IMPACT_POINT, IMPACT_NORMAL, 1.0)
	if _shows("splash"):
		WaterSplash.spawn(self, SPLASH_POINT, 1.0)
	if _shows("rattle"):
		ChainRattle.spawn(self, RATTLE_FROM, RATTLE_TO)


func _shows(effect: String) -> bool:
	return focus == "" or focus == "all" or focus == effect


func _frame_camera() -> void:
	var target := Vector3(0.0, 1.0, 0.0)
	var eye := Vector3(0.0, 9.0, 34.0)
	match focus:
		"spray":
			target = SPRAY_DIR.normalized() * RAFT_RADIUS + Vector3(1.5, 1.5, 1.0)
			eye = target + Vector3(2.0, 2.0, 9.0)
		"impact":
			target = IMPACT_POINT + Vector3(-0.5, 0.5, 0.5)
			eye = target + Vector3(-3.0, 1.8, 7.0)
		"splash":
			target = SPLASH_POINT + Vector3(0.0, 1.0, 0.0)
			eye = target + Vector3(1.0, 2.5, 8.0)
		"trail":
			target = TRAIL_CENTRE
			eye = target + Vector3(1.0, 3.0, 10.0)
		"rattle":
			target = (RATTLE_FROM + RATTLE_TO) * 0.5
			eye = target + Vector3(0.0, 1.0, 6.0)
	_camera.look_at_from_position(eye, target)
	_camera.current = true


func _build_stage() -> void:
	var raft := _add_mesh("Raft", _sphere(RAFT_RADIUS), _lit(Color(0.42, 0.43, 0.46), 0.8, 0.45))
	raft.position = Vector3.ZERO
	var water_plane := PlaneMesh.new()
	water_plane.size = Vector2(120.0, 120.0)
	var water := _add_mesh("Water", water_plane, _lit(Color(0.12, 0.36, 0.38), 0.0, 0.08))
	water.position = Vector3(0.0, WATER_Y, 0.0)
	var block := BoxMesh.new()
	block.size = Vector3(3.0, 6.0, 3.0)
	var stone := _add_mesh("Stone", block, _lit(Color(0.78, 0.69, 0.55), 0.0, 0.9))
	stone.position = Vector3(IMPACT_POINT.x, WATER_Y + 2.0, 0.0)
	var chain := CylinderMesh.new()
	chain.top_radius = 0.06
	chain.bottom_radius = 0.06
	chain.height = RATTLE_FROM.distance_to(RATTLE_TO)
	var rope := _add_mesh("Chain", chain, LinkSpray.steel_material())
	rope.global_transform = Transform3D(VfxKit.basis_from_normal(RATTLE_TO - RATTLE_FROM), (RATTLE_FROM + RATTLE_TO) * 0.5)
	_ball.mesh = _sphere(0.5)
	_ball.material_override = _lit(Color(0.16, 0.16, 0.17), 0.9, 0.5)


func _add_mesh(node_name: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	add_child(instance)
	return instance


static func _sphere(radius: float) -> SphereMesh:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	return sphere


static func _lit(albedo: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = albedo
	material.metallic = metallic
	material.roughness = roughness
	return material
