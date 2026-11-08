extends Node3D
## Visual indicator showing the ball's forward direction on the ground.

@export var enabled: bool = true
@export var ground_offset: float = 0.05  # Slightly above ground to prevent z-fighting
@export var arrow_scale: float = 1.0
@export var arrow_color: Color = Color(0.2, 0.8, 1.0, 0.7)
@export var rotation_speed: float = 5.0
@export var max_ground_distance: float = 2.0  # Max distance to raycast for ground
@export var ball_path: NodePath = "../Ball"

var _arrow_mesh: MeshInstance3D
var _target_rotation: float = 0.0
var _ball: Ball


func _ready() -> void:
	_ball = get_node(ball_path) as Ball
	_create_arrow_visual()
	visible = enabled


func _process(delta: float) -> void:
	if not enabled or not visible or not _ball:
		return
	
	# Calculate forward direction based on camera orientation
	var camera_basis := _ball._camera_basis
	var forward := -camera_basis.z
	forward.y = 0
	forward = forward.normalized()
	
	if forward.length_squared() > 0.01:
		_target_rotation = atan2(forward.x, forward.z)
	
	# Position on ground below ball using raycast
	var space_state := _ball.get_world_3d().direct_space_state
	var ray_origin := _ball.global_position
	var ray_end := ray_origin + Vector3.DOWN * max_ground_distance
	
	var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	query.exclude = [_ball]
	query.collision_mask = 1  # Ground layer
	
	var result := space_state.intersect_ray(query)
	if result:
		# Position on ground
		global_position = result.position + Vector3.UP * ground_offset
	else:
		# Fallback: position below ball at fixed distance
		global_position = _ball.global_position + Vector3.DOWN * 0.6
	
	# Reset rotation to only use Y axis (keep indicator flat on ground)
	# Smooth rotation around Y axis only
	var current_rot := rotation.y
	rotation = Vector3(0, lerp_angle(current_rot, _target_rotation, rotation_speed * delta), 0)


func _create_arrow_visual() -> void:
	_arrow_mesh = MeshInstance3D.new()
	add_child(_arrow_mesh)
	
	# Create arrow shape using ImmediateMesh
	var mesh := ImmediateMesh.new()
	_arrow_mesh.mesh = mesh
	
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	
	# Larger, flatter arrow on ground (pointing along +Z)
	var tip := Vector3(0, 0, 0.5) * arrow_scale
	var left := Vector3(-0.3, 0, -0.2) * arrow_scale
	var right := Vector3(0.3, 0, -0.2) * arrow_scale
	
	# Main triangle (arrow head)
	mesh.surface_add_vertex(tip)
	mesh.surface_add_vertex(left)
	mesh.surface_add_vertex(right)
	
	# Tail (shaft)
	var tail_left := Vector3(-0.1, 0, -0.2) * arrow_scale
	var tail_right := Vector3(0.1, 0, -0.2) * arrow_scale
	var tail_end_left := Vector3(-0.1, 0, -0.5) * arrow_scale
	var tail_end_right := Vector3(0.1, 0, -0.5) * arrow_scale
	
	mesh.surface_add_vertex(tail_left)
	mesh.surface_add_vertex(tail_end_left)
	mesh.surface_add_vertex(tail_end_right)
	
	mesh.surface_add_vertex(tail_left)
	mesh.surface_add_vertex(tail_end_right)
	mesh.surface_add_vertex(tail_right)
	
	mesh.surface_end()
	
	# Create material
	var material := StandardMaterial3D.new()
	material.albedo_color = arrow_color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = true
	_arrow_mesh.material_override = material


func set_enabled(value: bool) -> void:
	enabled = value
	visible = enabled
