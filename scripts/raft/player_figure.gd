class_name PlayerFigure
extends RefCounted
## Stand-in body for the player until the MakeHuman character is wired with arm IK: legs, a
## tunic torso, a leather harness, the head and the free (left) arm. The chain arm is the
## `WreckingRig`'s, since it follows the hand.


static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "Figure"
	var skin := _material(Color(0.62, 0.42, 0.3), 0.6)
	var linen := _material(Color(0.82, 0.74, 0.6), 0.85)
	var leather := _material(Color(0.36, 0.2, 0.1), 0.55)
	_part(root, _capsule(0.09, 0.85), skin, Vector3(-0.11, 0.43, 0.0))
	_part(root, _capsule(0.09, 0.85), skin, Vector3(0.11, 0.43, 0.0))
	_part(root, _capsule(0.2, 0.62), linen, Vector3(0.0, 1.02, 0.0))
	_part(root, _capsule(0.23, 0.42), skin, Vector3(0.0, 1.3, 0.0))
	var strap := _part(root, _box(Vector3(0.08, 0.62, 0.48)), leather, Vector3(0.0, 1.27, 0.0))
	strap.rotation = Vector3(0.0, 0.0, 0.6)
	_part(root, _box(Vector3(0.5, 0.08, 0.44)), leather, Vector3(0.0, 0.84, 0.0))
	_part(root, _sphere(0.13), skin, Vector3(0.0, 1.66, 0.0))
	var free_arm := _part(root, _capsule(0.065, 0.7), skin, Vector3(-0.3, 1.18, 0.05))
	free_arm.rotation = Vector3(0.2, 0.0, -0.25)
	return root


static func _part(parent: Node3D, mesh: Mesh, material: Material, position: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	parent.add_child(instance)
	return instance


static func _capsule(radius: float, height: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	return mesh


static func _sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return mesh


static func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


static func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material
