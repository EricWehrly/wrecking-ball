class_name GunSpec
extends Resource
## Greybox description of one kind of gun: a box that sits on the ball with its short axis pointing outward.

@export var size: Vector3 = Vector3(0.2, 0.1, 0.2)
@export var mass: float = 0.1
## Scene shown for this gun type, authored barrel along -Z with a `Muzzle` node at the tip (`tools/blender/gen_guns.py`).
## Empty keeps the greybox box. One scene per gun type is also the batching key for a future MultiMeshInstance3D per type.
@export var model: PackedScene

var _shape: BoxShape3D


func footprint_area() -> float:
	return size.x * size.z


func volume() -> float:
	return size.x * size.y * size.z


func collision_shape() -> BoxShape3D:
	if _shape == null:
		_shape = BoxShape3D.new()
		_shape.size = size
	return _shape
