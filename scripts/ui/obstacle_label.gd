extends WorldLabel
## Simple non-colliding 3D text label for obstacle identification

const DIM_ALPHA := 0.7


func _ready() -> void:
	super._ready()
	add_to_group("obstacle_labels")
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	modulate.a = DIM_ALPHA
