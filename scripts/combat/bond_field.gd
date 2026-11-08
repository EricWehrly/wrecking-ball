class_name BondField
extends RefCounted
## Bond hit points per attached gun. Kept beside the rig rather than inside it: `GunRig` knows which sockets touch
## (a count), this knows how worn each bond is.

var total: float = 0.0
var maximum_total: float = 0.0

var _current: Dictionary = {}
var _maximum: Dictionary = {}


func register(gun: Gun, maximum: float) -> void:
	forget(gun)
	var key := gun.get_instance_id()
	_current[key] = maximum
	_maximum[key] = maximum
	total += maximum
	maximum_total += maximum


func forget(gun: Gun) -> void:
	var key := gun.get_instance_id()
	if not _current.has(key):
		return
	total -= _current[key]
	maximum_total -= _maximum[key]
	_current.erase(key)
	_maximum.erase(key)


func has(gun: Gun) -> bool:
	return _current.has(gun.get_instance_id())


func count() -> int:
	return _current.size()


func strength_of(gun: Gun) -> float:
	return _current.get(gun.get_instance_id(), 0.0)


func ratio_of(gun: Gun) -> float:
	var key := gun.get_instance_id()
	if not _current.has(key) or _maximum[key] <= 0.0:
		return 0.0
	return _current[key] / _maximum[key]


## Returns what is left of the bond (never below zero).
func weaken(gun: Gun, amount: float) -> float:
	var key := gun.get_instance_id()
	if not _current.has(key):
		return 0.0
	var before: float = _current[key]
	var after := maxf(before - amount, 0.0)
	_current[key] = after
	total -= before - after
	return after


func clear() -> void:
	_current.clear()
	_maximum.clear()
	total = 0.0
	maximum_total = 0.0


func restore_all() -> void:
	for key in _current:
		_current[key] = _maximum[key]
	total = maximum_total
