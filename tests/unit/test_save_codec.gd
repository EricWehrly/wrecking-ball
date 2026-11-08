extends GutTest

var sample: Dictionary


func before_each() -> void:
	sample = {
		"components": [1, 2, 9, 31],
		"bodies": [1, 3],
		"prefs": {
			1: {
				"chains": [[2, 1], [7, 0, 6], [], [16], [19, 22], []],
				"rules": [{"when": 5, "present": true, "forbid": 2, "slot": 0}, {"when": 17, "present": false, "forbid": 8, "slot": 5}],
			},
		},
		"gems": {1: 4, 4: 200},
		"bosses": {1: 1, 3: 12},
		"recipes": {1: {"body": 5, "picks": [8, 30]}},
		"dimension": {"seed": 123456789012, "layers": [1, 2, 3], "name": "origin", "erosion": 0.25, "ratio": 0.1, "flag": true, "none": null, "neg": -5, "raw": PackedByteArray([1, 2, 255])},
	}


func after_each() -> void:
	SaveCodec.reset_hooks()


func _decode_ok(bytes: PackedByteArray) -> Dictionary:
	var result := SaveCodec.decode(bytes)
	assert_true(result.is_ok(), result.message)
	return result.data


func test_round_trip_preserves_every_section() -> void:
	var data := _decode_ok(SaveCodec.encode(sample))
	for key in ["components", "bodies", "prefs", "gems", "bosses", "recipes"]:
		assert_eq(data[key], sample[key], key)
	assert_eq(data["dimension"], sample["dimension"])


func test_empty_save_round_trips() -> void:
	var data := _decode_ok(SaveCodec.encode({}))
	assert_eq(data["components"], [])
	assert_eq(data["prefs"], {})
	assert_eq(data["dimension"], null)


func test_frame_starts_with_version_and_flags() -> void:
	var bytes := SaveCodec.encode(sample, {"compress": false})
	assert_eq(bytes[0], SaveCodec.FORMAT_VERSION)
	assert_eq(bytes[1], 0)


func test_equal_content_encodes_to_equal_bytes_regardless_of_insertion_order() -> void:
	var shuffled := {"gems": {4: 200, 1: 4}, "components": [31, 9, 2, 1], "bodies": [3, 1]}
	var ordered := {"components": [1, 2, 9, 31], "bodies": [1, 3], "gems": {1: 4, 4: 200}}
	assert_eq(SaveCodec.encode(shuffled), SaveCodec.encode(ordered))


func test_compression_never_makes_a_save_larger() -> void:
	var small := SaveCodec.encode(sample, {"compress": true})
	var plain := SaveCodec.encode(sample, {"compress": false})
	assert_lte(small.size(), plain.size())


func test_compression_kicks_in_for_repetitive_state_and_round_trips() -> void:
	var big := sample.duplicate(true)
	big["dimension"] = {"log": "abcabcabc".repeat(200)}
	var packed := SaveCodec.encode(big)
	assert_eq(packed[1] & SaveCodec.FLAG_DEFLATE, SaveCodec.FLAG_DEFLATE)
	assert_lt(packed.size(), SaveCodec.encode(big, {"compress": false}).size())
	assert_eq(_decode_ok(packed)["dimension"], big["dimension"])


func test_obfuscation_changes_bytes_and_round_trips() -> void:
	var plain := SaveCodec.encode(sample, {"compress": false})
	var hidden := SaveCodec.encode(sample, {"compress": false, "obfuscate": true})
	assert_ne(plain, hidden)
	assert_eq(hidden.size(), plain.size())
	assert_eq(_decode_ok(hidden)["gems"], sample["gems"])


func test_obfuscation_with_compression_round_trips() -> void:
	var big := sample.duplicate(true)
	big["dimension"] = {"log": "xyzzy".repeat(300)}
	assert_eq(_decode_ok(SaveCodec.encode(big, {"obfuscate": true}))["dimension"], big["dimension"])


func test_negative_code_is_refused_at_encode() -> void:
	sample["gems"] = {1: -3}
	assert_eq(SaveCodec.encode(sample).size(), 0)
	assert_push_error("does not fit")


func test_unsupported_dimension_value_is_refused_at_encode() -> void:
	sample["dimension"] = {"where": Vector3.ONE}
	assert_eq(SaveCodec.encode(sample).size(), 0)
	assert_push_error("does not fit")


func test_large_integers_round_trip() -> void:
	sample["dimension"] = {"big": 1 << 62, "small": -(1 << 62), "max": ~(1 << 63), "min": 1 << 63}
	assert_eq(_decode_ok(SaveCodec.encode(sample))["dimension"], sample["dimension"])


func test_truncation_at_every_length_is_rejected() -> void:
	var bytes := SaveCodec.encode(sample)
	for length in bytes.size():
		var result := SaveCodec.decode(bytes.slice(0, length))
		assert_false(result.is_ok(), "accepted a %d-byte prefix of %d" % [length, bytes.size()])
	assert_eq(SaveCodec.decode(PackedByteArray()).error, SaveDecodeResult.Code.TRUNCATED)


func test_any_single_flipped_byte_is_rejected() -> void:
	for compress in [false, true]:
		var bytes := SaveCodec.encode(sample, {"compress": compress})
		for i in bytes.size():
			var damaged := bytes.duplicate()
			damaged[i] = damaged[i] ^ 0x10
			assert_false(SaveCodec.decode(damaged).is_ok(), "flip at %d went unnoticed" % i)


func test_flipped_body_byte_reports_checksum_failure() -> void:
	var bytes := SaveCodec.encode(sample, {"compress": false})
	bytes[3] = bytes[3] ^ 0x01
	assert_eq(SaveCodec.decode(bytes).error, SaveDecodeResult.Code.BAD_CHECKSUM)


func test_newer_version_is_refused_before_anything_else() -> void:
	var bytes := SaveCodec.build_frame(SaveCodec.FORMAT_VERSION + 1, 0, PackedByteArray([1, 2, 3]))
	assert_eq(SaveCodec.decode(bytes).error, SaveDecodeResult.Code.VERSION_TOO_NEW)
	bytes[bytes.size() - 1] = bytes[bytes.size() - 1] ^ 0xFF
	assert_eq(SaveCodec.decode(bytes).error, SaveDecodeResult.Code.VERSION_TOO_NEW, "even with a bad checksum, the version is what the player needs to hear")


func test_old_version_without_a_reader_is_unsupported() -> void:
	var bytes := SaveCodec.build_frame(0, 0, PackedByteArray([0]))
	assert_eq(SaveCodec.decode(bytes).error, SaveDecodeResult.Code.VERSION_UNSUPPORTED)


func test_old_version_reader_and_migration_hooks_lift_the_data() -> void:
	SaveCodec.register_reader(0, _read_legacy_body)
	SaveCodec.register_migration(0, _migrate_legacy)
	var result := SaveCodec.decode(SaveCodec.build_frame(0, 0, PackedByteArray([3, 7, 9])))
	assert_true(result.is_ok(), result.message)
	assert_true(result.migrated)
	assert_eq(result.version, 0)
	assert_eq(result.data["components"], [3, 7, 9])


func test_old_version_without_migration_step_is_unsupported() -> void:
	SaveCodec.register_reader(0, _read_legacy_body)
	var result := SaveCodec.decode(SaveCodec.build_frame(0, 0, PackedByteArray([3])))
	assert_eq(result.error, SaveDecodeResult.Code.VERSION_UNSUPPORTED)


func test_old_version_reader_may_reject_its_body() -> void:
	SaveCodec.register_reader(0, _reject_body)
	SaveCodec.register_migration(0, _migrate_legacy)
	assert_eq(SaveCodec.decode(SaveCodec.build_frame(0, 0, PackedByteArray([1]))).error, SaveDecodeResult.Code.MALFORMED)


func test_valid_checksum_but_garbage_body_is_malformed() -> void:
	var garbage := SaveCodec.build_frame(SaveCodec.FORMAT_VERSION, 0, PackedByteArray([0xFF, 0xFF, 0xFF, 0xFF, 0xFF]))
	assert_eq(SaveCodec.decode(garbage).error, SaveDecodeResult.Code.MALFORMED)


func test_trailing_bytes_after_the_last_section_are_malformed() -> void:
	var body := SaveCodec.build_frame(SaveCodec.FORMAT_VERSION, 0, _plain_body_of(sample) + PackedByteArray([0]))
	assert_eq(SaveCodec.decode(body).error, SaveDecodeResult.Code.MALFORMED)


func test_forged_huge_count_does_not_hang_or_allocate() -> void:
	var writer := SaveBytesWriter.new()
	writer.write_varint(0)
	writer.write_varint(0)
	writer.write_varint(1)
	writer.write_varint(1)
	writer.write_varint(0x7FFFFFFF)
	var frame := SaveCodec.build_frame(SaveCodec.FORMAT_VERSION, 0, writer.bytes)
	assert_eq(SaveCodec.decode(frame).error, SaveDecodeResult.Code.MALFORMED)


func test_unknown_flags_are_malformed() -> void:
	var frame := SaveCodec.build_frame(SaveCodec.FORMAT_VERSION, 0x80, _plain_body_of(sample))
	assert_eq(SaveCodec.decode(frame).error, SaveDecodeResult.Code.MALFORMED)


func test_deflate_flag_over_non_deflate_body_fails_cleanly() -> void:
	var frame := SaveCodec.build_frame(SaveCodec.FORMAT_VERSION, SaveCodec.FLAG_DEFLATE, PackedByteArray([40, 1, 2, 3, 4]))
	assert_eq(SaveCodec.decode(frame).error, SaveDecodeResult.Code.DECOMPRESS_FAILED)
	assert_engine_error("err != 1", "the engine reports the bad stream itself")


func test_declared_raw_size_over_the_cap_is_rejected() -> void:
	var writer := SaveBytesWriter.new()
	writer.write_varint(SaveCodec.MAX_RAW_BODY_BYTES + 1)
	writer.write_bytes(PackedByteArray([1, 2, 3]))
	var frame := SaveCodec.build_frame(SaveCodec.FORMAT_VERSION, SaveCodec.FLAG_DEFLATE, writer.bytes)
	assert_eq(SaveCodec.decode(frame).error, SaveDecodeResult.Code.DECOMPRESS_FAILED)


func test_deeply_nested_dimension_state_is_refused_not_overflowed() -> void:
	var nested: Variant = 1
	for i in SaveValueCodec.MAX_DEPTH + 5:
		nested = [nested]
	sample["dimension"] = nested
	assert_eq(SaveCodec.encode(sample).size(), 0)
	assert_push_error("does not fit")


func test_crc32_matches_the_standard_check_value() -> void:
	assert_eq(SaveChecksum.crc32("123456789".to_ascii_buffer()), 0xCBF43926)


func test_varints_round_trip_at_byte_boundaries() -> void:
	var writer := SaveBytesWriter.new()
	var values := [0, 1, 127, 128, 16383, 16384, (1 << 31), (1 << 62)]
	for value in values:
		writer.write_varint(value)
	var reader := SaveBytesReader.new(writer.bytes)
	for value in values:
		assert_eq(reader.read_varint(), value)
	assert_false(reader.failed)
	assert_true(reader.at_end())


func test_overlong_varint_fails_the_read() -> void:
	var reader := SaveBytesReader.new(PackedByteArray([0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x01]))
	reader.read_varint()
	assert_true(reader.failed)


func _plain_body_of(data: Dictionary) -> PackedByteArray:
	var writer := SaveBytesWriter.new()
	SaveLayoutV1.write(writer, data)
	return writer.bytes


func _read_legacy_body(body: PackedByteArray) -> Variant:
	return {"legacy_components": Array(body)}


func _reject_body(_body: PackedByteArray) -> Variant:
	return null


func _migrate_legacy(old: Dictionary) -> Dictionary:
	return {"components": old["legacy_components"]}
