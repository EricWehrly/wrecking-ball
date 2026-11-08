class_name ChainRattle
extends VfxOneShot
## A chain snapping taut: a quick spray of small sparks and glints spread along the chain segment.

const SCENE_PATH := "res://scenes/vfx/chain_rattle.tscn"


static func spawn(parent: Node, from: Vector3, to: Vector3) -> Node3D:
	var rattle: ChainRattle = (load(SCENE_PATH) as PackedScene).instantiate()
	var span := to - from
	var axis := span.normalized() if span.length_squared() > 1e-6 else Vector3.RIGHT
	rattle.place(parent, (from + to) * 0.5, VfxKit.basis_from_normal(axis))
	rattle._launch(span.length())
	return rattle


func _launch(length: float) -> void:
	lifetime = 0.6
	var sparks := VfxKit.spark_emitter(clampi(int(length * 10.0), 8, 64), 180.0, 2.0, 6.5, 0.35, 0.03)
	var process := sparks.process_material as ParticleProcessMaterial
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(0.04, length * 0.5, 0.04)
	sparks.name = "Sparks"
	add_child(sparks)
