class_name SaveLayoutV1
extends RefCounted
## Version 1 body layout. Works on integer codes only; the catalog mapping to
## ids happens in `ProgressModel`. Every section is optional on input (missing
## = empty) and always written, so the reader is a straight line.
##
## Sections, in order, all varints unless noted:
##   components  byte count, then a bitset (bit N = component code N unlocked)
##   bodies      count, then ascending body codes delta-coded (altar-enabled bodies)
##   prefs       count, then per body: body code, slot count, per slot
##               {chain length, component codes (0 = leave empty)}, rule count,
##               per rule {when ref, forbid ref, slot << 1 | present}
##   gems        count, then {gem code, amount}
##   bosses      count, then {boss code, defeats}
##   recipes     count, then {boss code, body code, slot count, component codes}
##   dimension   one self-describing value (SaveValueCodec)

const MAX_COMPONENT_CODE := 0xFFFF


static func write(writer: SaveBytesWriter, data: Dictionary) -> void:
	_write_component_bitset(writer, data.get("components", []))
	_write_sorted_codes(writer, data.get("bodies", []))
	_write_prefs(writer, data.get("prefs", {}))
	_write_counts(writer, data.get("gems", {}))
	_write_counts(writer, data.get("bosses", {}))
	_write_recipes(writer, data.get("recipes", {}))
	SaveValueCodec.write_value(writer, data.get("dimension", null))


static func read(reader: SaveBytesReader) -> Dictionary:
	var out := {}
	out["components"] = _read_component_bitset(reader)
	out["bodies"] = _read_sorted_codes(reader)
	out["prefs"] = _read_prefs(reader)
	out["gems"] = _read_counts(reader)
	out["bosses"] = _read_counts(reader)
	out["recipes"] = _read_recipes(reader)
	out["dimension"] = SaveValueCodec.read_value(reader)
	return out


static func _write_component_bitset(writer: SaveBytesWriter, codes: Array) -> void:
	var highest := 0
	for code: int in codes:
		if code < 1 or code > MAX_COMPONENT_CODE:
			writer.failed = true
			return
		highest = maxi(highest, code)
	var bits := PackedByteArray()
	bits.resize((highest >> 3) + 1 if highest > 0 else 0)
	for code: int in codes:
		bits[code >> 3] = bits[code >> 3] | (1 << (code & 7))
	writer.write_varint(bits.size())
	writer.write_bytes(bits)


static func _read_component_bitset(reader: SaveBytesReader) -> Array:
	var bits := reader.read_bytes(reader.read_varint())
	var codes: Array = []
	for code in range(1, bits.size() * 8):
		if bits[code >> 3] & (1 << (code & 7)):
			codes.append(code)
	return codes


static func _write_sorted_codes(writer: SaveBytesWriter, codes: Array) -> void:
	var sorted := codes.duplicate()
	sorted.sort()
	writer.write_varint(sorted.size())
	var previous := 0
	for code: int in sorted:
		writer.write_varint(code - previous)
		previous = code


static func _read_sorted_codes(reader: SaveBytesReader) -> Array:
	var codes: Array = []
	var previous := 0
	for i in reader.read_count():
		previous += reader.read_varint()
		codes.append(previous)
	return codes


static func _write_prefs(writer: SaveBytesWriter, prefs: Dictionary) -> void:
	var body_codes := prefs.keys()
	body_codes.sort()
	writer.write_varint(body_codes.size())
	for body_code: int in body_codes:
		var entry: Dictionary = prefs[body_code]
		var chains: Array = entry.get("chains", [])
		var rules: Array = entry.get("rules", [])
		writer.write_varint(body_code)
		writer.write_varint(chains.size())
		for chain: Array in chains:
			writer.write_varint(chain.size())
			for code: int in chain:
				writer.write_varint(code)
		writer.write_varint(rules.size())
		for rule: Dictionary in rules:
			writer.write_varint(rule["when"])
			writer.write_varint(rule["forbid"])
			writer.write_varint((int(rule["slot"]) << 1) | (1 if rule["present"] else 0))


static func _read_prefs(reader: SaveBytesReader) -> Dictionary:
	var prefs := {}
	for i in reader.read_count():
		var body_code := reader.read_varint()
		var chains: Array = []
		for slot in reader.read_count():
			var chain: Array = []
			for j in reader.read_count():
				chain.append(reader.read_varint())
			chains.append(chain)
			if reader.failed:
				return prefs
		var rules: Array = []
		for j in reader.read_count():
			var when_ref := reader.read_varint()
			var forbid_ref := reader.read_varint()
			var packed := reader.read_varint()
			rules.append({"when": when_ref, "forbid": forbid_ref, "slot": packed >> 1, "present": (packed & 1) == 1})
		prefs[body_code] = {"chains": chains, "rules": rules}
		if reader.failed:
			break
	return prefs


static func _write_counts(writer: SaveBytesWriter, counts: Dictionary) -> void:
	var codes := counts.keys()
	codes.sort()
	writer.write_varint(codes.size())
	for code: int in codes:
		writer.write_varint(code)
		writer.write_varint(counts[code])


static func _read_counts(reader: SaveBytesReader) -> Dictionary:
	var counts := {}
	for i in reader.read_count():
		var code := reader.read_varint()
		counts[code] = reader.read_varint()
	return counts


static func _write_recipes(writer: SaveBytesWriter, recipes: Dictionary) -> void:
	var boss_codes := recipes.keys()
	boss_codes.sort()
	writer.write_varint(boss_codes.size())
	for boss_code: int in boss_codes:
		var recipe: Dictionary = recipes[boss_code]
		var picks: Array = recipe["picks"]
		writer.write_varint(boss_code)
		writer.write_varint(recipe["body"])
		writer.write_varint(picks.size())
		for code: int in picks:
			writer.write_varint(code)


static func _read_recipes(reader: SaveBytesReader) -> Dictionary:
	var recipes := {}
	for i in reader.read_count():
		var boss_code := reader.read_varint()
		var body_code := reader.read_varint()
		var picks: Array = []
		for j in reader.read_count():
			picks.append(reader.read_varint())
		recipes[boss_code] = {"body": body_code, "picks": picks}
	return recipes
