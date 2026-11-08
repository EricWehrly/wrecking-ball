class_name WaveDef
extends Resource

@export var entries: Array[WaveEntry] = []
## Seconds between spawns inside the wave.
@export var spawn_interval: float = 0.8
## Quiet time before this wave starts, counted from the previous wave being cleared.
@export var intermission_seconds: float = 4.0
