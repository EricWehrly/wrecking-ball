class_name FloatingCrate
extends RaftFrame
## A neutral crate floating between the rafts: flat on top, anyone may stand on it or cross it (it's
## nobody's raft, so landing on it is never a foul). It drifts and bumps like a raft (as a sphere of
## its half-diagonal) but never rolls. Standing on it, "up" is straight up; walking off an edge drops
## you.

const ABOVE_TOP_PULL := 2.0

## Half the crate's size: x and z the top's half-width and half-depth, y half its height.
@export var half_size := Vector3(0.8, 0.45, 0.8)
## How far its top stands out of the water (m).
@export var freeboard := 0.3


func _init() -> void:
	rolls = false
	density = 2.0


func _ready() -> void:
	radius = Vector2(half_size.x, half_size.z).length()
	_build_visual()


func rest_height() -> float:
	return WATER_LEVEL + freeboard - half_size.y


func top_y() -> float:
	return center().y + half_size.y


func holds(point: Vector3) -> bool:
	var offset := point - center()
	return absf(offset.x) <= half_size.x and absf(offset.z) <= half_size.z


func up_at(_point: Vector3) -> Vector3:
	return Vector3.UP


func height_at(point: Vector3) -> float:
	if not holds(point):
		return 1000.0
	return point.y - top_y()


func surface_point(point: Vector3, height: float = 0.0) -> Vector3:
	var offset := point - center()
	return Vector3(
		center().x + clampf(offset.x, -half_size.x, half_size.x),
		top_y() + height,
		center().z + clampf(offset.z, -half_size.z, half_size.z))


## A walker just over the top falls straight onto it, whatever the rafts around pull.
func attraction(point: Vector3) -> float:
	var over := height_at(point)
	if over >= -0.1 and over <= ABOVE_TOP_PULL:
		return INF
	return 0.0


func _build_visual() -> void:
	var box := MeshInstance3D.new()
	box.name = "Crate"
	var mesh := BoxMesh.new()
	mesh.size = half_size * 2.0
	box.mesh = mesh
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.31, 0.18)
	wood.roughness = 0.85
	box.material_override = wood
	add_child(box)
	for side in [-1.0, 1.0]:
		var band := MeshInstance3D.new()
		var band_mesh := BoxMesh.new()
		band_mesh.size = Vector3(half_size.x * 2.04, 0.08, 0.1)
		band.mesh = band_mesh
		var iron := StandardMaterial3D.new()
		iron.albedo_color = Color(0.2, 0.2, 0.21)
		iron.metallic = 0.8
		iron.roughness = 0.5
		band.material_override = iron
		band.position = Vector3(0.0, 0.0, side * half_size.z * 0.6)
		box.add_child(band)
