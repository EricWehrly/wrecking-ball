class_name GunCatalog
extends RefCounted
## Component and body definitions plus the tag and dimension tables. Greybox
## content lives in `resources/guns/placeholder_catalog.json`.

const PLACEHOLDER_PATH := "res://resources/guns/placeholder_catalog.json"

var bodies: Dictionary = {}
var components: Dictionary = {}
var tag_codes: Dictionary = {}
var gem_codes: Dictionary = {}
var boss_codes: Dictionary = {}
var dimensions: Array[StringName] = []

var _component_by_code: Dictionary = {}
var _body_by_code: Dictionary = {}
var _tag_by_code: Dictionary = {}
var _gem_by_code: Dictionary = {}
var _boss_by_code: Dictionary = {}


static func load_placeholder() -> GunCatalog:
	return load_from_file(PLACEHOLDER_PATH)


static func load_from_file(path: String) -> GunCatalog:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("GunCatalog: cannot open %s" % path)
		return GunCatalog.new()
	return from_dict(JSON.parse_string(file.get_as_text()))


static func from_dict(data: Dictionary) -> GunCatalog:
	var catalog := GunCatalog.new()
	for tag_name: String in data.get("tags", {}):
		catalog.tag_codes[StringName(tag_name)] = int(data["tags"][tag_name])
		catalog._tag_by_code[int(data["tags"][tag_name])] = StringName(tag_name)
	for gem_name: String in data.get("gems", {}):
		catalog.gem_codes[StringName(gem_name)] = int(data["gems"][gem_name])
		catalog._gem_by_code[int(data["gems"][gem_name])] = StringName(gem_name)
	for boss_name: String in data.get("bosses", {}):
		catalog.boss_codes[StringName(boss_name)] = int(data["bosses"][boss_name])
		catalog._boss_by_code[int(data["bosses"][boss_name])] = StringName(boss_name)
	for dimension_id: String in data.get("dimensions", []):
		catalog.dimensions.append(StringName(dimension_id))
	for entry: Dictionary in data.get("components", []):
		catalog.add_component(GunComponentDef.from_dict(entry))
	for entry: Dictionary in data.get("bodies", []):
		catalog.add_body(GunBodyDef.from_dict(entry))
	return catalog


func add_component(def: GunComponentDef) -> void:
	components[def.id] = def
	_component_by_code[def.code] = def


func add_body(def: GunBodyDef) -> void:
	bodies[def.id] = def
	_body_by_code[def.code] = def


func component(id: StringName) -> GunComponentDef:
	return components.get(id)


func component_by_code(code: int) -> GunComponentDef:
	return _component_by_code.get(code)


func body(id: StringName) -> GunBodyDef:
	return bodies.get(id)


func body_by_code(code: int) -> GunBodyDef:
	return _body_by_code.get(code)


func tag_name(code: int) -> StringName:
	return _tag_by_code.get(code, &"")


func gem_name(code: int) -> StringName:
	return _gem_by_code.get(code, &"")


func boss_name(code: int) -> StringName:
	return _boss_by_code.get(code, &"")


## Components introduced by any of the given dimensions: the stock a run at
## that dimensional complexity can draw on.
func stock_for_dimensions(active_dimensions: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for def: GunComponentDef in components.values():
		if active_dimensions.has(def.introducing_dimension):
			out.append(def.id)
	out.sort_custom(name_less)
	return out


## StringName's own `<` is not alphabetical; sort ids through this.
static func name_less(a: StringName, b: StringName) -> bool:
	return String(a) < String(b)


func max_component_code() -> int:
	var highest := 0
	for code: int in _component_by_code:
		highest = maxi(highest, code)
	return highest


## Components of one slot type, ordered by code, for stable UI lists.
func components_for_slot_type(slot_type: GunSlotType.Kind) -> Array[GunComponentDef]:
	var out: Array[GunComponentDef] = []
	for def: GunComponentDef in components.values():
		if def.slot_type == slot_type:
			out.append(def)
	out.sort_custom(_by_code)
	return out


func all_component_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in components:
		out.append(id)
	return out


## Authoring mistakes: duplicate codes, defaults of the wrong slot type, unknown tags.
func problems() -> PackedStringArray:
	var out := PackedStringArray()
	var seen_codes: Dictionary = {}
	for def: GunComponentDef in components.values():
		if def.code <= 0:
			out.append("component %s has code %d (must be > 0)" % [def.id, def.code])
		if seen_codes.has(def.code):
			out.append("component code %d used by %s and %s" % [def.code, seen_codes[def.code], def.id])
		seen_codes[def.code] = def.id
		for tag in def.tags:
			if not tag_codes.has(tag):
				out.append("component %s uses unregistered tag %s" % [def.id, tag])
	for body_def: GunBodyDef in bodies.values():
		for i in body_def.slot_count():
			var default_id := body_def.slot_default(i)
			if default_id == &"":
				continue
			var default_def := component(default_id)
			if default_def == null:
				out.append("body %s slot %s default %s is not a component" % [body_def.id, body_def.slot_key(i), default_id])
			elif default_def.slot_type != body_def.slot_type(i):
				out.append("body %s slot %s default %s has the wrong slot type" % [body_def.id, body_def.slot_key(i), default_id])
	return out


static func _by_code(a: GunComponentDef, b: GunComponentDef) -> bool:
	return a.code < b.code
