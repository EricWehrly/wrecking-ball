class_name SaveDecodeResult
extends RefCounted

enum Code { OK, TRUNCATED, VERSION_TOO_NEW, VERSION_UNSUPPORTED, BAD_CHECKSUM, MALFORMED, DECOMPRESS_FAILED }

var error: Code = Code.OK
var message: String = ""
var data: Dictionary = {}
## Version byte found in the input.
var version: int = 0
## True when `data` was lifted from an older layout by migration hooks.
var migrated: bool = false


static func failure(p_error: Code, p_message: String) -> SaveDecodeResult:
	var result := SaveDecodeResult.new()
	result.error = p_error
	result.message = p_message
	return result


func is_ok() -> bool:
	return error == Code.OK
