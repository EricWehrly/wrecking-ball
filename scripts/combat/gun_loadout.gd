class_name GunLoadout
extends RefCounted
## Adds and removes guns in bursts for dev scenes and tests. It fills the first free sockets in the lattice's even
## fill order, so it stays correct after guns have broken away from arbitrary sockets (`GunRig.fill_evenly` assumes
## the occupied sockets are exactly the first N of that order).


## Attaches `count` guns, cycling through `specs`. Returns how many fit.
static func add_guns(ball: Ball, rig: GunRig, count: int, specs: Array[GunSpec]) -> int:
	var lattice := GunSocketLattice.for_capacity(GunRig.SOCKET_CAPACITY)
	var added := 0
	var cursor := 0
	while added < count and cursor < lattice.fill_order.size():
		var socket_index := lattice.fill_order[cursor]
		cursor += 1
		if rig.socket_occupant(socket_index) != null:
			continue
		var gun := Gun.new()
		gun.spec = specs[(rig.attached_count()) % specs.size()]
		ball.get_parent().add_child(gun)
		if not rig.attach_now(gun, socket_index, true):
			gun.queue_free()
			continue
		added += 1
	return added


## Removes the most recently attached guns and frees them. Returns how many were removed.
static func remove_guns(rig: GunRig, count: int) -> int:
	var guns := rig.attached_guns()
	var removed := 0
	while removed < count and not guns.is_empty():
		var gun: Gun = guns.pop_back()
		if rig.detach(gun):
			gun.queue_free()
			removed += 1
	return removed
