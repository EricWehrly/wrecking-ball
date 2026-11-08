@tool
class_name ColosseumMeshKit
extends RefCounted
## Reusable masonry pieces built into an EnvMeshBuffer. Local frame: +X along the wall, +Y up,
## front face on z = 0 facing +Z, depth running to -Z.


## Wall with a round-headed opening centred on x = 0: front face, intrados, jamb faces, optional back face.
static func add_arch_wall(buffer: EnvMeshBuffer, half_width: float, base_y: float, top_y: float,
		spring_y: float, radius: float, depth: float, segments: int, with_back: bool,
		intrados_tint: Color = Color(0.7, 0.68, 0.64)) -> void:
	for face_z: float in ([0.0, -depth] if with_back else [0.0]):
		var normal: Vector3 = Vector3.BACK if face_z == 0.0 else Vector3.FORWARD
		buffer.add_quad(Vector3(-half_width, base_y, face_z), Vector3(-radius, base_y, face_z),
			Vector3(-radius, spring_y, face_z), Vector3(-half_width, spring_y, face_z), normal)
		buffer.add_quad(Vector3(radius, base_y, face_z), Vector3(half_width, base_y, face_z),
			Vector3(half_width, spring_y, face_z), Vector3(radius, spring_y, face_z), normal)
		var angles: Array[float] = []
		for step: int in segments + 1:
			angles.append(PI * (1.0 - float(step) / float(segments)))
		angles.append(atan2(top_y - spring_y, -half_width))
		angles.append(atan2(top_y - spring_y, half_width))
		angles.sort()
		angles.reverse()
		var centre: Vector3 = Vector3(0.0, spring_y, face_z)
		for index: int in angles.size() - 1:
			var a0: float = angles[index]
			var a1: float = angles[index + 1]
			if absf(a0 - a1) < 0.0001:
				continue
			var inner0: Vector3 = centre + Vector3(cos(a0), sin(a0), 0.0) * radius
			var inner1: Vector3 = centre + Vector3(cos(a1), sin(a1), 0.0) * radius
			var outer0: Vector3 = centre + _ray_to_rect(a0, half_width, top_y - spring_y)
			var outer1: Vector3 = centre + _ray_to_rect(a1, half_width, top_y - spring_y)
			buffer.add_quad(inner0, outer0, outer1, inner1, normal)

	var saved_tint: Color = buffer.tint
	buffer.tint = intrados_tint
	for step: int in segments:
		var a0: float = PI * (1.0 - float(step) / float(segments))
		var a1: float = PI * (1.0 - float(step + 1) / float(segments))
		var d0: Vector3 = Vector3(cos(a0), sin(a0), 0.0)
		var d1: Vector3 = Vector3(cos(a1), sin(a1), 0.0)
		var p0: Vector3 = Vector3(0.0, spring_y, 0.0) + d0 * radius
		var p1: Vector3 = Vector3(0.0, spring_y, 0.0) + d1 * radius
		var arc0: float = radius * (PI - a0)
		var arc1: float = radius * (PI - a1)
		buffer.add_triangle_full(p0, p1, p1 + Vector3.FORWARD * depth, -d0, -d1, -d1,
			Vector2(arc0, 0.0), Vector2(arc1, 0.0), Vector2(arc1, depth))
		buffer.add_triangle_full(p0, p1 + Vector3.FORWARD * depth, p0 + Vector3.FORWARD * depth, -d0, -d1, -d0,
			Vector2(arc0, 0.0), Vector2(arc1, depth), Vector2(arc0, depth))
	buffer.add_quad(Vector3(-radius, base_y, 0.0), Vector3(-radius, spring_y, 0.0),
		Vector3(-radius, spring_y, -depth), Vector3(-radius, base_y, -depth), Vector3.RIGHT)
	buffer.add_quad(Vector3(radius, base_y, 0.0), Vector3(radius, spring_y, 0.0),
		Vector3(radius, spring_y, -depth), Vector3(radius, base_y, -depth), Vector3.LEFT)
	buffer.tint = saved_tint


static func _ray_to_rect(angle: float, half_width: float, height: float) -> Vector3:
	var direction: Vector2 = Vector2(cos(angle), sin(angle))
	var distance: float = INF
	if absf(direction.x) > 0.00001:
		distance = minf(distance, half_width / absf(direction.x))
	if direction.y > 0.00001:
		distance = minf(distance, height / direction.y)
	return Vector3(direction.x * distance, direction.y * distance, 0.0)


## One arcade bay of `width`: arch, impost bands, cornice, and an engaged column on its +X pier.
static func build_bay(width: float, height: float, spring: float, column_radius: float) -> ArrayMesh:
	var buffer: EnvMeshBuffer = EnvMeshBuffer.new()
	var half: float = width * 0.5
	var radius: float = ColosseumLayout.ARCH_RADIUS
	var cornice_bottom: float = height - 0.6
	add_arch_wall(buffer, half, 0.0, cornice_bottom, spring, radius, ColosseumLayout.BAY_DEPTH, 14, false)
	var projection: float = ColosseumLayout.CORNICE_PROJECTION
	buffer.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, height - 0.3, projection * 0.5 - 0.3)),
		Vector3(width, 0.6, projection + 0.6))
	buffer.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, cornice_bottom - 0.2, 0.08)), Vector3(width, 0.4, 0.16))
	var pier_half: float = (half - radius) * 0.5
	for side: float in [-1.0, 1.0]:
		var pier_centre: float = side * (radius + pier_half)
		buffer.add_box(Transform3D(Basis.IDENTITY, Vector3(pier_centre, spring - 0.18, 0.07)),
			Vector3(pier_half * 2.0, 0.36, 0.14))
	var keystone: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, spring + radius + 0.05, 0.08))
	buffer.add_box(keystone, Vector3(0.55, 0.7, 0.16))
	var column_top: float = cornice_bottom - 0.8
	buffer.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(half, 0.0, 0.0)), column_radius, column_radius * 0.9,
		column_top, 7, false, PI)
	buffer.add_box(Transform3D(Basis.IDENTITY, Vector3(half, column_top + 0.2, 0.25)),
		Vector3(column_radius * 2.6, 0.4, column_radius + 0.5))
	buffer.add_box(Transform3D(Basis.IDENTITY, Vector3(half, cornice_bottom - 0.6, 0.3)),
		Vector3(column_radius * 2.9, 0.4, column_radius + 0.6))
	return buffer.to_mesh()


static func build_column(radius: float, height: float, with_capital: bool) -> ArrayMesh:
	var buffer: EnvMeshBuffer = EnvMeshBuffer.new()
	buffer.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.15, 0.0)), Vector3(radius * 2.5, 0.3, radius * 2.5))
	buffer.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0)), radius, radius * 0.88,
		height - (0.9 if with_capital else 0.3), 10, not with_capital)
	if with_capital:
		buffer.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(0.0, height - 0.6, 0.0)), radius * 0.9, radius * 1.3, 0.35, 10, false)
		buffer.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, height - 0.12, 0.0)), Vector3(radius * 2.9, 0.25, radius * 2.9))
	return buffer.to_mesh()


## Column drum of unit height, origin at its base centre.
static func build_drum(radius: float) -> ArrayMesh:
	var buffer: EnvMeshBuffer = EnvMeshBuffer.new()
	buffer.add_cylinder(Transform3D.IDENTITY, radius, radius, 1.0, 12, true)
	var flipped: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO)
	buffer.add_cylinder(flipped, radius, radius, 0.0, 12, true)
	return buffer.to_mesh()


static func build_capital() -> ArrayMesh:
	var buffer: EnvMeshBuffer = EnvMeshBuffer.new()
	buffer.add_cylinder(Transform3D.IDENTITY, 0.62, 0.95, 0.45, 12, false)
	buffer.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, 0.0)), Vector3(2.0, 0.3, 2.0))
	return buffer.to_mesh()


static func build_unit_box() -> ArrayMesh:
	var buffer: EnvMeshBuffer = EnvMeshBuffer.new()
	buffer.add_box(Transform3D.IDENTITY, Vector3.ONE)
	return buffer.to_mesh()


static func multimesh_instance(mesh: Mesh, transforms: Array[Transform3D], material: Material,
		colors: PackedColorArray = PackedColorArray(), custom: PackedColorArray = PackedColorArray(),
		cast_shadows: bool = true) -> MultiMeshInstance3D:
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = not colors.is_empty()
	multimesh.use_custom_data = not custom.is_empty()
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for index: int in transforms.size():
		multimesh.set_instance_transform(index, transforms[index])
		if multimesh.use_colors:
			multimesh.set_instance_color(index, colors[index])
		if multimesh.use_custom_data:
			multimesh.set_instance_custom_data(index, custom[index])
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


static func mesh_instance(mesh: Mesh, material: Material, cast_shadows: bool = true) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance
