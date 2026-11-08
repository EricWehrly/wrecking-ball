class_name Gun
extends Node3D
## One greybox gun. A `GunRig` moves it through the states; the gun itself only keeps its own state and drifts after
## being knocked off.

enum State { FREE, PULLED, HOLDING, ATTACHED }
enum Placement { SURFACE, INTERIOR }

const FREE_GROUP := &"free_guns"
const DRIFT_DRAG := 2.0
const MODEL_NODE := &"Model"
const MUZZLE_NODE := &"Muzzle"
const GREYBOX_MUZZLE := Vector3(0.0, 0.12, 0.0)
const SHARED_MATERIAL := preload("res://resources/guns/gun_material.tres")
## Turns a model's barrel (-Z) onto the gun's outward axis (+Y).
const BARREL_TO_OUTWARD := Basis(Vector3.RIGHT, PI / 2.0)

@export var spec: GunSpec

var state: State = State.FREE
var placement: Placement = Placement.SURFACE
var socket_index: int = -1
var hold_elapsed: float = 0.0
var cooldown_left: float = 0.0
var drift_velocity: Vector3 = Vector3.ZERO
var placed_layout: int = -1
var collision_node: Node3D
var joint_node: Node3D

var _model_meshes: Array[MeshInstance3D] = []
var _muzzle_local: Vector3 = GREYBOX_MUZZLE


func _ready() -> void:
	if spec == null:
		spec = GunSpec.new()
	if get_child_count() == 0:
		if spec.model != null:
			_add_model()
		else:
			_add_greybox_mesh()
	set_physics_process(false)
	_update_group()


func _physics_process(delta: float) -> void:
	cooldown_left = maxf(cooldown_left - delta, 0.0)
	if state == State.FREE and drift_velocity.length_squared() > 0.0001:
		global_position += drift_velocity * delta
		drift_velocity = drift_velocity.move_toward(Vector3.ZERO, DRIFT_DRAG * delta * maxf(drift_velocity.length(), 1.0))
	elif cooldown_left <= 0.0:
		set_physics_process(false)


func set_state(new_state: State) -> void:
	state = new_state
	_update_group()


## Where a shot leaves the gun, in the gun's own frame (+Y is outward).
func muzzle_position() -> Vector3:
	return _muzzle_local


func has_model() -> bool:
	return not _model_meshes.is_empty()


## 0 is the gun as authored, 1 is fully worn (bond about to break). Only model guns take it; the greybox box is tinted by
## `GunPresentation`.
func set_wear(amount: float) -> void:
	for mesh in _model_meshes:
		mesh.set_instance_shader_parameter(&"wear", amount)


func can_be_pulled() -> bool:
	return state == State.FREE and cooldown_left <= 0.0


## Knocked loose: keeps drifting along `velocity` and ignores the magnet for `cooldown` seconds.
func release(velocity: Vector3, cooldown: float) -> void:
	drift_velocity = velocity
	cooldown_left = cooldown
	hold_elapsed = 0.0
	socket_index = -1
	set_state(State.FREE)
	set_physics_process(true)


func _update_group() -> void:
	if not is_inside_tree():
		return
	if state == State.FREE and not is_in_group(FREE_GROUP):
		add_to_group(FREE_GROUP)
	elif state != State.FREE and is_in_group(FREE_GROUP):
		remove_from_group(FREE_GROUP)


func _add_greybox_mesh() -> void:
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = spec.size
	mesh_instance.mesh = box
	add_child(mesh_instance)


func _add_model() -> void:
	var model := spec.model.instantiate() as Node3D
	model.name = MODEL_NODE
	model.transform = Transform3D(BARREL_TO_OUTWARD, Vector3(0.0, -spec.size.y * 0.5, 0.0))
	add_child(model)
	_collect_model_meshes(model)
	var muzzle := model.get_node_or_null(NodePath(MUZZLE_NODE)) as Node3D
	if muzzle != null:
		_muzzle_local = model.transform * muzzle.position


func _collect_model_meshes(node: Node) -> void:
	for child in node.get_children():
		var mesh := child as MeshInstance3D
		if mesh != null:
			mesh.material_override = SHARED_MATERIAL
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_model_meshes.append(mesh)
		_collect_model_meshes(child)
