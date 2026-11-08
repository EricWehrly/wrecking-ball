class_name SaveValueCodec
extends RefCounted
## Self-describing encoding for the opaque parts of a save (the dimension
## state). Supports null, bool, int, float, String/StringName, Array,
## Dictionary and PackedByteArray; anything else fails the write. StringNames
## come back as Strings.

enum Tag { NIL, FALSE, TRUE, INT, FLOAT32, FLOAT64, STRING, ARRAY, DICT, BYTES }

const MAX_DEPTH := 32


static func write_value(writer: SaveBytesWriter, value: Variant, depth: int = 0) -> void:
	if depth > MAX_DEPTH:
		writer.failed = true
		return
	match typeof(value):
		TYPE_NIL:
			writer.write_u8(Tag.NIL)
		TYPE_BOOL:
			writer.write_u8(Tag.TRUE if value else Tag.FALSE)
		TYPE_INT:
			writer.write_u8(Tag.INT)
			writer.write_zigzag(value)
		TYPE_FLOAT:
			_write_float(writer, value)
		TYPE_STRING, TYPE_STRING_NAME:
			writer.write_u8(Tag.STRING)
			writer.write_string(String(value))
		TYPE_ARRAY:
			writer.write_u8(Tag.ARRAY)
			writer.write_varint(value.size())
			for item in value:
				write_value(writer, item, depth + 1)
		TYPE_DICTIONARY:
			writer.write_u8(Tag.DICT)
			writer.write_varint(value.size())
			for key in _ordered_keys(value):
				write_value(writer, key, depth + 1)
				write_value(writer, value[key], depth + 1)
		TYPE_PACKED_BYTE_ARRAY:
			writer.write_u8(Tag.BYTES)
			writer.write_varint(value.size())
			writer.write_bytes(value)
		_:
			writer.failed = true


static func read_value(reader: SaveBytesReader, depth: int = 0) -> Variant:
	if depth > MAX_DEPTH:
		reader.failed = true
		return null
	match reader.read_u8():
		Tag.NIL:
			return null
		Tag.FALSE:
			return false
		Tag.TRUE:
			return true
		Tag.INT:
			return reader.read_zigzag()
		Tag.FLOAT32:
			return reader.read_f32()
		Tag.FLOAT64:
			return reader.read_f64()
		Tag.STRING:
			return reader.read_string()
		Tag.ARRAY:
			var items: Array = []
			for i in reader.read_count():
				items.append(read_value(reader, depth + 1))
				if reader.failed:
					break
			return items
		Tag.DICT:
			var entries: Dictionary = {}
			for i in reader.read_count():
				var key: Variant = read_value(reader, depth + 1)
				entries[key] = read_value(reader, depth + 1)
				if reader.failed:
					break
			return entries
		Tag.BYTES:
			return reader.read_bytes(reader.read_varint())
		_:
			reader.failed = true
			return null


static func _write_float(writer: SaveBytesWriter, value: float) -> void:
	var narrow := PackedFloat32Array([value])
	if narrow[0] == value or is_nan(value):
		writer.write_u8(Tag.FLOAT32)
		writer.write_f32(value)
	else:
		writer.write_u8(Tag.FLOAT64)
		writer.write_f64(value)


## Sorted when every key is an int or every key is text, so equal content
## always encodes to equal bytes; otherwise insertion order.
static func _ordered_keys(dict: Dictionary) -> Array:
	var keys := dict.keys()
	var all_int := true
	var all_text := true
	for key in keys:
		all_int = all_int and typeof(key) == TYPE_INT
		all_text = all_text and (typeof(key) == TYPE_STRING or typeof(key) == TYPE_STRING_NAME)
	if all_int:
		keys.sort()
	elif all_text:
		keys.sort_custom(_text_less)
	return keys


static func _text_less(a: Variant, b: Variant) -> bool:
	return String(a) < String(b)
