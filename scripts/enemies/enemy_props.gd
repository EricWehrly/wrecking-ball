class_name EnemyProps
extends RefCounted
## Weapon props held at a grip. A prop's blade points along its +Y with the grip at the origin.
## Loads `res://assets/weapons/<name>.glb` (its `Grip` node at the hand) when it exists, otherwise
## builds a primitive stand-in.

const WEAPONS_DIR := "res://assets/weapons/"


## `[right_hand, left_hand]`; either may be null.
static func for_weapon(weapon: EnemyArchetype.Weapon) -> Array[Node3D]:
	match weapon:
		EnemyArchetype.Weapon.SWORD_AND_SHIELD:
			return [_prop("gladius", _gladius), _prop("scutum", _scutum)]
		EnemyArchetype.Weapon.SPEAR:
			return [_prop("spear", _spear), null]
		EnemyArchetype.Weapon.HAND_AXES:
			return [_prop("hand_axe", _hand_axe), _prop("hand_axe", _hand_axe)]
		EnemyArchetype.Weapon.NET_AND_TRIDENT:
			return [_prop("trident", _trident), _prop("net", _net)]
		EnemyArchetype.Weapon.GREAT_AXE:
			return [_prop("great_axe", _great_axe), null]
		EnemyArchetype.Weapon.SCISSOR:
			return [_prop("gladius", _gladius), _prop("arbelas", _arbelas)]
		EnemyArchetype.Weapon.LASSO:
			return [_prop("pugio", _pugio), _prop("lasso_coil", _lasso_coil)]
		EnemyArchetype.Weapon.BASH_SHIELD:
			return [_prop("bash_shield", _bash_shield), null]
		EnemyArchetype.Weapon.JAVELINS:
			return [_prop("javelin", _javelin), _prop("javelin_bundle", _javelin_bundle)]
		EnemyArchetype.Weapon.POLE_HOOK:
			return [_prop("pole_hook", _pole_hook), null]
		EnemyArchetype.Weapon.CAESTUS:
			return [_prop("caestus", _caestus), _prop("caestus", _caestus)]
	return [null, null]


static func _prop(file_name: String, build: Callable) -> Node3D:
	var path := WEAPONS_DIR + file_name + ".glb"
	if ResourceLoader.exists(path):
		var scene := (load(path) as PackedScene).instantiate() as Node3D
		var grip := scene.find_child("Grip", true, false) as Node3D
		var holder := Node3D.new()
		holder.name = file_name
		holder.add_child(scene)
		if grip != null:
			scene.transform = grip.transform.affine_inverse()
		return holder
	var built := build.call() as Node3D
	built.name = file_name
	return built


static func _gladius() -> Node3D:
	var root := Node3D.new()
	_box(root, Vector3(0.05, 0.5, 0.012), Vector3(0, 0.34, 0), _steel())
	_box(root, Vector3(0.16, 0.03, 0.04), Vector3(0, 0.08, 0), _bronze())
	_cylinder(root, 0.018, 0.12, Vector3(0, 0.0, 0), _leather())
	_sphere(root, 0.03, Vector3(0, -0.07, 0), _bronze())
	return root


static func _scutum() -> Node3D:
	var root := Node3D.new()
	_box(root, Vector3(0.62, 0.95, 0.05), Vector3(0, 0, -0.06), _painted(Color(0.55, 0.12, 0.1)))
	_sphere(root, 0.09, Vector3(0, 0, -0.1), _bronze())
	_box(root, Vector3(0.64, 0.04, 0.06), Vector3(0, 0.47, -0.06), _bronze())
	_box(root, Vector3(0.64, 0.04, 0.06), Vector3(0, -0.47, -0.06), _bronze())
	return root


static func _spear() -> Node3D:
	var root := Node3D.new()
	_cylinder(root, 0.02, 2.4, Vector3(0, 0.6, 0), _wood())
	_cone(root, 0.04, 0.3, Vector3(0, 1.95, 0), _steel())
	return root


static func _hand_axe() -> Node3D:
	var root := Node3D.new()
	_cylinder(root, 0.02, 0.55, Vector3(0, 0.15, 0), _wood())
	_box(root, Vector3(0.03, 0.16, 0.16), Vector3(0, 0.36, -0.07), _steel())
	return root


static func _great_axe() -> Node3D:
	var root := Node3D.new()
	_cylinder(root, 0.03, 1.5, Vector3(0, 0.35, 0), _wood())
	_box(root, Vector3(0.05, 0.42, 0.4), Vector3(0, 0.95, -0.18), _steel())
	_box(root, Vector3(0.04, 0.24, 0.14), Vector3(0, 0.95, 0.1), _steel())
	return root


static func _trident() -> Node3D:
	var root := Node3D.new()
	_cylinder(root, 0.018, 1.9, Vector3(0, 0.45, 0), _wood())
	_box(root, Vector3(0.3, 0.03, 0.03), Vector3(0, 1.4, 0), _bronze())
	for x in [-0.14, 0.0, 0.14]:
		_cone(root, 0.02, 0.3, Vector3(x, 1.56, 0), _bronze())
	return root


## A steel tube over the forearm ending in a crescent blade: the chain catches in its crook.
static func _arbelas() -> Node3D:
	var root := Node3D.new()
	_cylinder(root, 0.06, 0.4, Vector3(0, -0.1, 0), _steel())
	var crescent := TorusMesh.new()
	crescent.inner_radius = 0.16
	crescent.outer_radius = 0.2
	crescent.rings = 12
	crescent.ring_segments = 4
	var blade := _add(root, crescent, Vector3(0, 0.22, 0), _steel())
	blade.rotation = Vector3(PI / 2.0, 0.0, 0.0)
	return root


static func _pugio() -> Node3D:
	var root := Node3D.new()
	_box(root, Vector3(0.04, 0.26, 0.01), Vector3(0, 0.2, 0), _steel())
	_cylinder(root, 0.016, 0.1, Vector3(0, 0.0, 0), _leather())
	return root


static func _lasso_coil() -> Node3D:
	var root := Node3D.new()
	var coil := TorusMesh.new()
	coil.inner_radius = 0.14
	coil.outer_radius = 0.18
	var ring := _add(root, coil, Vector3.ZERO, _rope())
	ring.rotation = Vector3(0.0, 0.0, PI / 2.0)
	return root


## A tall shield held out front by its grip, with a heavy iron boss to bash with.
static func _bash_shield() -> Node3D:
	var root := Node3D.new()
	_box(root, Vector3(0.7, 1.1, 0.06), Vector3(0, 0.2, -0.12), _painted(Color(0.2, 0.25, 0.45)))
	_sphere(root, 0.12, Vector3(0, 0.2, -0.18), _steel())
	return root


static func _javelin() -> Node3D:
	var root := Node3D.new()
	_cylinder(root, 0.015, 1.4, Vector3(0, 0.3, 0), _wood())
	_cone(root, 0.035, 0.2, Vector3(0, 1.1, 0), _steel())
	return root


static func _javelin_bundle() -> Node3D:
	var root := Node3D.new()
	for x in [-0.03, 0.0, 0.03]:
		_cylinder(root, 0.013, 1.2, Vector3(x, 0.2, 0), _wood())
	return root


static func _pole_hook() -> Node3D:
	var root := Node3D.new()
	_cylinder(root, 0.022, 2.6, Vector3(0, 0.7, 0), _wood())
	_box(root, Vector3(0.03, 0.22, 0.03), Vector3(0, 2.05, 0), _steel())
	_box(root, Vector3(0.03, 0.03, 0.16), Vector3(0, 2.15, -0.07), _steel())
	return root


## Leather-bound fist with an iron knuckle plate.
static func _caestus() -> Node3D:
	var root := Node3D.new()
	_box(root, Vector3(0.1, 0.12, 0.11), Vector3(0, 0.03, 0), _leather())
	_box(root, Vector3(0.11, 0.04, 0.05), Vector3(0, 0.08, -0.04), _steel())
	return root


static func _net() -> Node3D:
	var root := Node3D.new()
	_sphere(root, 0.17, Vector3(0, 0.05, 0), _rope())
	return root


static func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(parent, mesh, at, material)


static func _cylinder(parent: Node3D, radius: float, length: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 8
	return _add(parent, mesh, at, material)


static func _cone(parent: Node3D, radius: float, length: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 6
	return _add(parent, mesh, at, material)


static func _sphere(parent: Node3D, radius: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	return _add(parent, mesh, at, material)


static func _add(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	parent.add_child(instance)
	return instance


static func _material(colour: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.metallic = metallic
	material.roughness = roughness
	return material


static func _steel() -> StandardMaterial3D:
	return _material(Color(0.6, 0.6, 0.62), 0.9, 0.35)


static func _bronze() -> StandardMaterial3D:
	return _material(Color(0.72, 0.5, 0.25), 0.9, 0.4)


static func _wood() -> StandardMaterial3D:
	return _material(Color(0.4, 0.27, 0.15), 0.0, 0.8)


static func _leather() -> StandardMaterial3D:
	return _material(Color(0.3, 0.18, 0.1), 0.0, 0.7)


static func _rope() -> StandardMaterial3D:
	return _material(Color(0.62, 0.55, 0.4), 0.0, 0.95)


static func _painted(colour: Color) -> StandardMaterial3D:
	return _material(colour, 0.0, 0.65)
