class_name BeatClock
extends RefCounted
## A musical clock with no audio. `beat_seconds` is one whole note; the clock ticks on eighth notes, so every cadence is
## "every Nth tick" and all guns of one cadence fire on the same tick (the grouping in Weapons-System.md).

enum Cadence { WHOLE, HALF, QUARTER, EIGHTH }

const TICKS_PER_BEAT := 8
const MIN_BEAT_SECONDS := 0.2
## A long frame hitch replays at most this many ticks; the rest are skipped but tick_index stays phase-locked.
const MAX_TICKS_PER_ADVANCE := 16
const PERIOD_TICKS: Array[int] = [8, 4, 2, 1]

var beat_seconds: float = 2.0:
	set(value):
		beat_seconds = maxf(value, MIN_BEAT_SECONDS)
var tick_index: int = 0

var _carry: float = 0.0


func tick_seconds() -> float:
	return beat_seconds / TICKS_PER_BEAT


## Returns how many ticks to process this step: indices `tick_index - result + 1` through `tick_index`.
func advance(delta: float) -> int:
	_carry += delta
	var step := tick_seconds()
	var elapsed := int(_carry / step)
	_carry -= elapsed * step
	tick_index += elapsed
	return mini(elapsed, MAX_TICKS_PER_ADVANCE)


func beat_number() -> int:
	return floori(float(tick_index) / TICKS_PER_BEAT)


## Position inside the current beat, 0 to 1.
func beat_phase() -> float:
	return (float(tick_index % TICKS_PER_BEAT) + _carry / tick_seconds()) / TICKS_PER_BEAT


static func period_ticks(cadence: Cadence) -> int:
	return PERIOD_TICKS[cadence]


static func is_due(cadence: Cadence, tick: int) -> bool:
	return tick % PERIOD_TICKS[cadence] == 0


static func cadence_name(cadence: Cadence) -> String:
	return Cadence.keys()[cadence].to_lower()
