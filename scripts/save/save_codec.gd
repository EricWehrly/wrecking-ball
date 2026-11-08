class_name SaveCodec
extends RefCounted
## Save model dictionary <-> compact bytes.
##
## Frame:  [version u8] [flags u8] [body ...] [crc32 of everything before, 4 bytes LE]
##
## Layers, innermost first, each optional and recorded in `flags`:
##   1. body layout   `SaveLayoutV1` (varints; the size-critical part)
##   2. DEFLATE       FLAG_DEFLATE; body becomes varint(raw length) + deflated bytes;
##                    only used when it is actually smaller
##   3. obfuscation   FLAG_OBFUSCATED; XOR keystream over the body, off by default.
##                    Discourages casual editing; it is not encryption.
## The checksum covers the transformed bytes, so damage is caught before any
## layer is undone.
##
## Versions: `FORMAT_VERSION` is the layout `encode` writes. A reader for an
## older layout is registered with `register_reader`, and `register_migration`
## lifts its dictionary one version at a time. The frame itself never changes.

const FORMAT_VERSION := 1
const FLAG_DEFLATE := 1
const FLAG_OBFUSCATED := 2
const KNOWN_FLAGS := FLAG_DEFLATE | FLAG_OBFUSCATED
const CHECKSUM_BYTES := 4
const HEADER_BYTES := 2
const MAX_RAW_BODY_BYTES := 1 << 20
const OBFUSCATION_SEED := 0x5EED1E57

## version -> Callable(body: PackedByteArray) -> Variant (Dictionary, or null when malformed)
static var _readers: Dictionary = {}
## from_version -> Callable(Dictionary) -> Dictionary, producing from_version + 1
static var _migrations: Dictionary = {}


## Options: `compress` (default true), `obfuscate` (default false). Returns an
## empty array when the data holds something the layout cannot store.
static func encode(data: Dictionary, options: Dictionary = {}) -> PackedByteArray:
	var writer := SaveBytesWriter.new()
	SaveLayoutV1.write(writer, data)
	if writer.failed:
		push_error("SaveCodec.encode: data does not fit the save layout")
		return PackedByteArray()
	var body := writer.bytes
	var flags := 0
	if options.get("compress", true):
		var deflated := _deflate(body)
		if not deflated.is_empty() and deflated.size() < body.size():
			body = deflated
			flags |= FLAG_DEFLATE
	if options.get("obfuscate", false):
		body = _xor_stream(body)
		flags |= FLAG_OBFUSCATED
	return build_frame(FORMAT_VERSION, flags, body)


static func decode(bytes: PackedByteArray) -> SaveDecodeResult:
	if bytes.size() < HEADER_BYTES + CHECKSUM_BYTES:
		return SaveDecodeResult.failure(SaveDecodeResult.Code.TRUNCATED, "input is %d bytes, a frame needs at least %d" % [bytes.size(), HEADER_BYTES + CHECKSUM_BYTES])
	var version := bytes[0]
	if version > FORMAT_VERSION:
		return SaveDecodeResult.failure(SaveDecodeResult.Code.VERSION_TOO_NEW, "save version %d is newer than this build (%d)" % [version, FORMAT_VERSION])
	if not _checksum_matches(bytes):
		return SaveDecodeResult.failure(SaveDecodeResult.Code.BAD_CHECKSUM, "checksum mismatch (damaged, truncated or mistyped)")
	if not _readers.has(version) and version != FORMAT_VERSION:
		return SaveDecodeResult.failure(SaveDecodeResult.Code.VERSION_UNSUPPORTED, "no reader for save version %d" % version)
	var flags := bytes[1]
	if flags & ~KNOWN_FLAGS:
		return SaveDecodeResult.failure(SaveDecodeResult.Code.MALFORMED, "unknown flags 0x%02x" % flags)
	var body := bytes.slice(HEADER_BYTES, bytes.size() - CHECKSUM_BYTES)
	if flags & FLAG_OBFUSCATED:
		body = _xor_stream(body)
	if flags & FLAG_DEFLATE:
		body = _inflate(body)
		if body.is_empty():
			return SaveDecodeResult.failure(SaveDecodeResult.Code.DECOMPRESS_FAILED, "body would not decompress")
	var parsed: Variant = (_readers[version] as Callable).call(body) if _readers.has(version) else _read_current(body)
	if not parsed is Dictionary:
		return SaveDecodeResult.failure(SaveDecodeResult.Code.MALFORMED, "body does not parse as version %d" % version)
	var result := SaveDecodeResult.new()
	result.version = version
	var data: Dictionary = parsed
	var at := version
	while at < FORMAT_VERSION:
		if not _migrations.has(at):
			return SaveDecodeResult.failure(SaveDecodeResult.Code.VERSION_UNSUPPORTED, "no migration from version %d" % at)
		data = (_migrations[at] as Callable).call(data)
		at += 1
		result.migrated = true
	result.data = data
	return result


## Hooks for layouts other than the current one. The reader returns the
## dictionary in that version's own shape, or null when the body is malformed.
static func register_reader(version: int, reader: Callable) -> void:
	_readers[version] = reader


static func register_migration(from_version: int, step: Callable) -> void:
	_migrations[from_version] = step


static func reset_hooks() -> void:
	_readers.clear()
	_migrations.clear()


## Wraps an already-transformed body in a frame; for reader hooks and tooling.
static func build_frame(version: int, flags: int, body: PackedByteArray) -> PackedByteArray:
	var frame := PackedByteArray([version, flags])
	frame.append_array(body)
	_append_checksum(frame)
	return frame


static func _read_current(body: PackedByteArray) -> Variant:
	var reader := SaveBytesReader.new(body)
	var data := SaveLayoutV1.read(reader)
	if reader.failed or not reader.at_end():
		return null
	return data


static func _append_checksum(frame: PackedByteArray) -> void:
	var crc := SaveChecksum.crc32(frame)
	for shift in [0, 8, 16, 24]:
		frame.append((crc >> shift) & 0xFF)


static func _checksum_matches(frame: PackedByteArray) -> bool:
	var end := frame.size() - CHECKSUM_BYTES
	var stored := 0
	for i in CHECKSUM_BYTES:
		stored |= frame[end + i] << (8 * i)
	return stored == SaveChecksum.crc32(frame, 0, end)


static func _deflate(body: PackedByteArray) -> PackedByteArray:
	var writer := SaveBytesWriter.new()
	writer.write_varint(body.size())
	writer.write_bytes(body.compress(FileAccess.COMPRESSION_DEFLATE))
	return writer.bytes


static func _inflate(packed: PackedByteArray) -> PackedByteArray:
	var reader := SaveBytesReader.new(packed)
	var raw_size := reader.read_varint()
	if reader.failed or raw_size < 1 or raw_size > MAX_RAW_BODY_BYTES:
		return PackedByteArray()
	return reader.read_bytes(reader.remaining()).decompress(raw_size, FileAccess.COMPRESSION_DEFLATE)


static func _xor_stream(input: PackedByteArray) -> PackedByteArray:
	var out := input.duplicate()
	var state := OBFUSCATION_SEED
	for i in out.size():
		state ^= (state << 13) & 0xFFFFFFFF
		state ^= state >> 17
		state ^= (state << 5) & 0xFFFFFFFF
		out[i] = out[i] ^ (state & 0xFF)
	return out
