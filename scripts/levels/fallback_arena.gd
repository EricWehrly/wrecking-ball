class_name FallbackArena
extends RefCounted
## Sky, sun and a water plane for the raft sandbox when the drowned-colosseum scene is not there.


static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "FallbackArena"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.32, 0.55, 0.85)
	sky_material.sky_horizon_color = Color(0.85, 0.8, 0.7)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	var world := WorldEnvironment.new()
	world.environment = environment
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, 30.0, 0.0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	root.add_child(sun)
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(200.0, 200.0)
	water.mesh = plane
	var water_material := StandardMaterial3D.new()
	water_material.albedo_color = Color(0.12, 0.32, 0.3)
	water_material.roughness = 0.08
	water_material.metallic = 0.3
	water.material_override = water_material
	water.position = Vector3(0.0, -3.0, 0.0)
	root.add_child(water)
	return root
