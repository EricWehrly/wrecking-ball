class_name SaveChecksum
extends RefCounted
## CRC-32 (IEEE, reflected). Detects accidental damage and typos in a
## hand-copied password; it is not tamper protection.

const POLYNOMIAL := 0xEDB88320

static var _table: PackedInt64Array = PackedInt64Array()


static func crc32(bytes: PackedByteArray, from: int = 0, to: int = -1) -> int:
	_ensure_table()
	var end := bytes.size() if to < 0 else to
	var crc := 0xFFFFFFFF
	for i in range(from, end):
		crc = _table[(crc ^ bytes[i]) & 0xFF] ^ (crc >> 8)
	return crc ^ 0xFFFFFFFF


static func _ensure_table() -> void:
	if not _table.is_empty():
		return
	_table.resize(256)
	for n in 256:
		var c := n
		for bit in 8:
			c = (c >> 1) ^ POLYNOMIAL if c & 1 else c >> 1
		_table[n] = c
