class_name GunSlotType
extends RefCounted
## Kinds of component slot a gun body can offer. Order is part of the save
## format only through names in the catalog, never through these ints.

enum Kind { STOCK, BARREL, GRIP, FOREGRIP, RAIL, HILT, BLADE, FRAME }

const NAMES: Dictionary = {
	Kind.STOCK: &"stock",
	Kind.BARREL: &"barrel",
	Kind.GRIP: &"grip",
	Kind.FOREGRIP: &"foregrip",
	Kind.RAIL: &"rail",
	Kind.HILT: &"hilt",
	Kind.BLADE: &"blade",
	Kind.FRAME: &"frame",
}


static func name_of(kind: Kind) -> StringName:
	return NAMES[kind]


## -1 for an unknown name.
static func kind_from_name(slot_name: StringName) -> int:
	for kind: int in NAMES:
		if NAMES[kind] == slot_name:
			return kind
	return -1
