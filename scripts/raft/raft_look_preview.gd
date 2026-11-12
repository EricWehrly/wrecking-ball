class_name RaftLookPreview
extends Node3D
## Look-dev stage for the wound-chain raft: water at y = -3, the raft, then scripted strikes on the
## camera side. With env RAFT_LOOK_CAPTURE_DIR set it saves before/after screenshots there and quits.

const RAFT_RADIUS := 6.0
const WATER_Y := -3.0
const STRIKE_FRAME := 40
const SHOTS := {"before": 30, "whip": 75, "after": 330}

var links: RaftLinks
var raft: RaftFrame
var _frame := 0
var _capture_dir := ""


func _ready() -> void:
	_capture_dir = OS.get_environment("RAFT_LOOK_CAPTURE_DIR")
	_build_stage()
	var camera := Camera3D.new()
	camera.fov = 55.0
	add_child(camera)
	camera.look_at_from_position(Vector3(3.0, 4.0, 17.0), Vector3(0.0, -0.5, 0.0))
	camera.current = true


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == STRIKE_FRAME:
		strike_camera_side()


func _process(_delta: float) -> void:
	if _capture_dir == "":
		return
	for shot_name in SHOTS:
		if SHOTS[shot_name] == _frame:
			get_viewport().get_texture().get_image().save_png("%s/raft_%s.png" % [_capture_dir, shot_name])
	if _frame > SHOTS["after"]:
		get_tree().quit()


func strike_camera_side() -> void:
	for index in 36:
		var y := 0.55 - 1.1 * fmod(float(index) * 0.618034, 1.0)
		var angle := PI * 0.5 + (float(index) / 36.0 - 0.5) * PI * 1.3
		var ring := sqrt(1.0 - y * y)
		var point := raft.position + Vector3(cos(angle) * ring, y, sin(angle) * ring) * RAFT_RADIUS
		links.strike(point, 1.6, 400, (point - Vector3(0, 0, 3)).normalized() * 9.0)
	print("RAFT_LOOK links=%d mass=%.2f target_radius=%.2f can_hold=%s" % [links.link_count(), links.mass_fraction(), links.target_radius(), links.can_hold_rider()])


func _build_stage() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky_material := ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40.0, 25.0, 0.0)
	sun.shadow_enabled = true
	add_child(sun)
	var water_plane := PlaneMesh.new()
	water_plane.size = Vector2(160.0, 160.0)
	var water_material := StandardMaterial3D.new()
	water_material.albedo_color = Color(0.12, 0.36, 0.38)
	water_material.roughness = 0.08
	var water := MeshInstance3D.new()
	water.mesh = water_plane
	water.material_override = water_material
	water.position = Vector3(0.0, WATER_Y, 0.0)
	add_child(water)
	raft = RaftFrame.new()
	raft.radius = RAFT_RADIUS
	raft.position = Vector3(0.0, WATER_Y - 0.02 * RAFT_RADIUS, 0.0)
	add_child(raft)
	links = RaftLinks.new()
	raft.add_child(links)
	links.build(RAFT_RADIUS)
