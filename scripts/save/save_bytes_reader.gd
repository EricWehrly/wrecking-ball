class_name SaveBytesReader
extends RefCounted
## Bounds-checked reader over untrusted bytes. Any overrun or malformed varint
## sets `failed` and returns a zero value; callers check `failed` once at the end.

var failed: bool = false

var _bytes: PackedByteArray
var _position: int = 0


func _init(p_bytes: PackedByteArray) -> void:
	_bytes = p_bytes


func remaining() -> int:
	return _bytes.size() - _position


func at_end() -> bool:
	return _position >= _bytes.size()


func read_u8() -> int:
	if remaining() < 1:
		failed = true
		return 0
	var value := _bytes[_position]
	_position += 1
	return value


## Unsigned; a value needing the sign bit fails the read.
func read_varint() -> int:
	var value := read_raw_varint()
	if value < 0:
		failed = true
		return 0
	return value


func read_zigzag() -> int:
	var raw := read_raw_varint()
	return ((raw >> 1) & 0x7FFFFFFFFFFFFFFF) ^ -(raw & 1)


func read_raw_varint() -> int:
	var value := 0
	for index in 10:
		if remaining() < 1:
			failed = true
			return 0
		var byte := _bytes[_position]
		_position += 1
		var shift := index * 7
		if index == 9 and byte > 1:
			failed = true
			return 0
		value |= (byte & 0x7F) << shift
		if byte < 0x80:
			return value
	failed = true
	return 0


## A count of items that each take at least one byte; refuses counts the
## remaining input cannot possibly hold, so a forged count cannot drive a long loop.
func read_count() -> int:
	var count := read_varint()
	if count > remaining():
		failed = true
		return 0
	return count


func read_bytes(length: int) -> PackedByteArray:
	if length < 0 or length > remaining():
		failed = true
		return PackedByteArray()
	var out := _bytes.slice(_position, _position + length)
	_position += length
	return out


func read_string() -> String:
	var length := read_varint()
	return read_bytes(length).get_string_from_utf8()


func read_f32() -> float:
	if remaining() < 4:
		failed = true
		return 0.0
	var value := _bytes.decode_float(_position)
	_position += 4
	return value


func read_f64() -> float:
	if remaining() < 8:
		failed = true
		return 0.0
	var value := _bytes.decode_double(_position)
	_position += 8
	return value
