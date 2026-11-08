class_name TrackAssembly
extends RefCounted
## Builds a TrackSpec into scene nodes: one StaticBody3D per layer holding a greybox mesh and concave trimesh shapes.
## The mesh data and paths are kept so callers (the dev scene, tests) can inspect or place things without re-deriving.

const LAYER_COLORS: Array[Color] = [
	Color(0.62, 0.64, 0.68), Color(0.78, 0.55, 0.40), Color(0.45, 0.62, 0.78), Color(0.60, 0.74, 0.50),
]
const BOWL_COLOR_SHIFT := -0.08
const SPAWN_HEIGHT_METRES := 1.4
const SPAWN_RUN_DIAMETERS := 2.0

var spec: TrackSpec
var root: Node3D
var paths: Array[TrackPath] = []
var path_meshes: Array[TrackMeshData] = []
var bowl_meshes: Array[TrackMeshData] = []


static func build(track_spec: TrackSpec) -> TrackAssembly:
	var assembly := TrackAssembly.new()
	assembly.spec = track_spec
	assembly.root = Node3D.new()
	assembly.root.name = "Track"
	for layer in track_spec.layers:
		assembly._build_layer(layer)
	return assembly


func layer_count() -> int:
	return paths.size()


## Where to drop a ball for layer `layer_index`: above the track a couple of diameters in (not on the start edge,
## where a ball can balance on the cap's rim), facing along it.
func spawn_transform(layer_index: int) -> Transform3D:
	var path := paths[layer_index]
	var layer_scale := spec.layers[layer_index].scale
	var sample := 0
	var travelled := 0.0
	for i in range(1, path.sample_count()):
		travelled += path.positions[i].distance_to(path.positions[i - 1])
		sample = i
		if travelled >= SPAWN_RUN_DIAMETERS * layer_scale:
			break
	var frame := path.frame_at(sample)
	return Transform3D(frame, path.positions[sample] + frame.y * SPAWN_HEIGHT_METRES * maxf(layer_scale, 1.0))


func total_triangle_count() -> int:
	var total := 0
	for data in path_meshes:
		total += data.triangle_count()
	for data in bowl_meshes:
		total += data.triangle_count()
	return total


func _build_layer(layer: TrackLayer) -> void:
	var path := TrackPath.from_layer(layer)
	paths.append(path)
	var rings := TrackProfile.rings_for(layer.profile_kind, layer.profile_params, layer.scale)
	var path_data := TrackMeshBuilder.sweep(path, rings)
	if layer.profile_kind == TrackLayer.RAILS:
		path_data.append(_ties_for(layer, path))
	path_meshes.append(path_data)
	var bowl_data := TrackMeshData.new()
	if path.has_bowl():
		bowl_data = TrackMeshBuilder.bowl(path.bowl, _bowl_thickness(layer))
	bowl_meshes.append(bowl_data)

	var body := StaticBody3D.new()
	body.name = "Layer%d" % layer.index
	body.add_to_group("ground")
	root.add_child(body)
	var base_color := LAYER_COLORS[layer.index % LAYER_COLORS.size()]
	_add_piece(body, "Path", path_data, base_color)
	_add_piece(body, "Bowl", bowl_data, base_color.lightened(BOWL_COLOR_SHIFT))


func _add_piece(body: StaticBody3D, piece_name: String, data: TrackMeshData, color: Color) -> void:
	if data.is_empty():
		return
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = piece_name + "Mesh"
	mesh_instance.mesh = data.to_array_mesh()
	mesh_instance.material_override = _greybox_material(color)
	body.add_child(mesh_instance)
	var collision := CollisionShape3D.new()
	collision.name = piece_name + "Collision"
	collision.shape = data.to_collision_shape()
	body.add_child(collision)


func _greybox_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material


func _bowl_thickness(layer: TrackLayer) -> float:
	return 0.6 * layer.scale


func _ties_for(layer: TrackLayer, path: TrackPath) -> TrackMeshData:
	var kind := TrackLayer.RAILS
	var params := layer.profile_params
	var scale := layer.scale
	var gap := TrackProfile.param(kind, params, "gap") * scale
	var radius := TrackProfile.param(kind, params, "rail_radius") * scale
	var tie_height := TrackProfile.param(kind, params, "tie_height") * scale
	var spacing := TrackProfile.param(kind, params, "tie_spacing") * scale
	return TrackMeshBuilder.rail_ties(path, spacing, gap * 0.5 + radius * 2.0, tie_height * 0.5, radius + tie_height * 0.5)
