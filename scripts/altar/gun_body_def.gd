class_name GunBodyDef
extends RefCounted
## A base gun type. `slots` is ordered: that order is the resolve order and the
## slot index the save format uses, so append, never insert or reorder.
## A slot entry is `{key: StringName, type: GunSlotType.Kind, default: StringName}`;
## `default` is the part the body ships with ("" for none).

var id: StringName
var code: int
var display_name: String
var is_boss_weapon: bool = false
var slots: Array[Dictionary] = []


func slot_count() -> int:
	return slots.size()


func slot_key(index: int) -> StringName:
	return slots[index].key


func slot_type(index: int) -> GunSlotType.Kind:
	return slots[index].type


func slot_default(index: int) -> StringName:
	return slots[index].default


## -1 when the body has no such slot.
func slot_index(key: StringName) -> int:
	for i in slots.size():
		if slots[i].key == key:
			return i
	return -1


static func from_dict(data: Dictionary) -> GunBodyDef:
	var def := GunBodyDef.new()
	def.id = StringName(data["id"])
	def.code = int(data["code"])
	def.display_name = String(data.get("name", data["id"]))
	def.is_boss_weapon = bool(data.get("boss_weapon", false))
	for slot: Dictionary in data["slots"]:
		def.slots.append({
			"key": StringName(slot["key"]),
			"type": GunSlotType.kind_from_name(StringName(slot["type"])),
			"default": StringName(slot.get("default", "")),
		})
	return def
