class_name FloatingCrate
extends RaftFrame
## A neutral floating bridge between the rafts: a long flat-topped crate, laid across a gap
## (`lay_along`), that anyone may stand on or cross (it's nobody's raft, so landing on it is never a
## foul). It drifts and bumps like a raft (as a sphere of its half-width, so its ends can rest
## against the rafts it spans) but never rolls. Standing on it, "up" is straight up; walking off an
## edge drops you.

const ABOVE_TOP_PULL := 2.0

## Half the crate's size: x its half-length (along the bridge), z its half-width, y half its height.
@export var half_size := Vector3(2.0, 0.3, 0.6)
## How far its top stands out of the water (m).
@export var freeboard := 0.2


func _init() -> void:
	rolls = false
	density = 2.0


func _ready() -> void:
	radius = half_size.z
	super._ready()
	_build_visual()


func rest_height() -> float:
	return WATER_LEVEL + freeboard - half_size.y


func top_y() -> float:
	return center().y + half_size.y


## Turns the bridge (about the vertical only) so its length runs along `direction`.
func lay_along(direction: Vector3) -> void:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.length_squared() < 1e-8:
		return
	global_basis = Basis(Vector3.UP, atan2(-flat.z, flat.x))


## `point` relative to the centre in the bridge's own frame (x along it, z across).
func _local(point: Vector3) -> Vector3:
	return global_basis.orthonormalized().inverse() * (point - center())


func holds(point: Vector3) -> bool:
	var offset := _local(point)
	return absf(offset.x) <= half_size.x and absf(offset.z) <= half_size.z


func up_at(_point: Vector3) -> Vector3:
	return Vector3.UP


func height_at(point: Vector3) -> float:
	if not holds(point):
		return 1000.0
	return point.y - top_y()


func surface_point(point: Vector3, height: float = 0.0) -> Vector3:
	var offset := _local(point)
	var clamped := Vector3(clampf(offset.x, -half_size.x, half_size.x), 0.0, clampf(offset.z, -half_size.z, half_size.z))
	var world := center() + global_basis.orthonormalized() * clamped
	return Vector3(world.x, top_y() + height, world.z)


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
		band_mesh.size = Vector3(0.1, half_size.y * 2.04, half_size.z * 2.04)
		band.mesh = band_mesh
		var iron := StandardMaterial3D.new()
		iron.albedo_color = Color(0.2, 0.2, 0.21)
		iron.metallic = 0.8
		iron.roughness = 0.5
		band.material_override = iron
		band.position = Vector3(side * half_size.x * 0.6, 0.0, 0.0)
		box.add_child(band)
