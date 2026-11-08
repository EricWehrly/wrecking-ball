class_name GunComponentDef
extends RefCounted
## One swappable gun part. `code` is the permanent integer the save format uses
## for it: never reuse or renumber one (0 is reserved for "no component").
## `stats` are additive modifiers keyed by stat name; `tags` drive conditional
## preference rules ("silencer", "explosive").

var id: StringName
var code: int
var display_name: String
var slot_type: GunSlotType.Kind = GunSlotType.Kind.BARREL
var introducing_dimension: StringName
var stats: Dictionary = {}
var tags: Array[StringName] = []


## A rule reference may name a tag or this component's own id.
func matches_reference(reference: StringName) -> bool:
	return reference == id or tags.has(reference)


static func from_dict(data: Dictionary) -> GunComponentDef:
	var def := GunComponentDef.new()
	def.id = StringName(data["id"])
	def.code = int(data["code"])
	def.display_name = String(data.get("name", data["id"]))
	def.slot_type = GunSlotType.kind_from_name(StringName(data["slot"])) as GunSlotType.Kind
	def.introducing_dimension = StringName(data.get("dimension", ""))
	def.stats = (data.get("stats", {}) as Dictionary).duplicate()
	for tag: String in data.get("tags", []):
		def.tags.append(StringName(tag))
	return def
