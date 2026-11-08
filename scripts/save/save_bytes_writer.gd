class_name SaveBytesWriter
extends RefCounted
## Append-only byte buffer with LEB128 varints. A misuse (negative unsigned
## value, unsupported type) sets `failed` instead of throwing, so the caller
## can reject the whole save in one check.

var bytes := PackedByteArray()
var failed: bool = false


func write_u8(value: int) -> void:
	bytes.append(value & 0xFF)


## Unsigned; a negative value fails the write.
func write_varint(value: int) -> void:
	if value < 0:
		failed = true
		return
	write_raw_varint(value)


## Signed, zigzag mapped so small magnitudes stay short.
func write_zigzag(value: int) -> void:
	write_raw_varint((value << 1) ^ (value >> 63))


## Treats the 64 bits as unsigned, so a set sign bit costs the full 10 bytes.
func write_raw_varint(value: int) -> void:
	while value < 0 or value >= 0x80:
		bytes.append((value & 0x7F) | 0x80)
		value = (value >> 7) & 0x01FFFFFFFFFFFFFF
	bytes.append(value)


func write_bytes(data: PackedByteArray) -> void:
	bytes.append_array(data)


func write_string(text: String) -> void:
	var utf8 := text.to_utf8_buffer()
	write_varint(utf8.size())
	bytes.append_array(utf8)


func write_f32(value: float) -> void:
	var packed := PackedByteArray()
	packed.resize(4)
	packed.encode_float(0, value)
	bytes.append_array(packed)


func write_f64(value: float) -> void:
	var packed := PackedByteArray()
	packed.resize(8)
	packed.encode_double(0, value)
	bytes.append_array(packed)
