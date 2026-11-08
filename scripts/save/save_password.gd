class_name SavePassword
extends RefCounted
## Bytes <-> typeable text (Crockford base32, groups of five). Decoding ignores
## case, dashes and spaces and reads O as 0 and I/L as 1, so a hand-copied
## password survives the usual slips; a wrong character still fails the checksum.

const ALPHABET := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const GROUP_SIZE := 5


static func encode(bytes: PackedByteArray) -> String:
	var symbols := ""
	var buffer := 0
	var bit_count := 0
	for byte in bytes:
		buffer = (buffer << 8) | byte
		bit_count += 8
		while bit_count >= 5:
			bit_count -= 5
			symbols += ALPHABET[(buffer >> bit_count) & 31]
	if bit_count > 0:
		symbols += ALPHABET[(buffer << (5 - bit_count)) & 31]
	var groups := PackedStringArray()
	for start in range(0, symbols.length(), GROUP_SIZE):
		groups.append(symbols.substr(start, GROUP_SIZE))
	return "-".join(groups)


## Empty when the text holds a character outside the alphabet.
static func decode(text: String) -> PackedByteArray:
	var out := PackedByteArray()
	var buffer := 0
	var bit_count := 0
	for character in text.to_upper():
		if character == "-" or character == " ":
			continue
		var value := ALPHABET.find(_normalized(character))
		if value < 0:
			return PackedByteArray()
		buffer = ((buffer << 5) | value) & 0xFFFFFF
		bit_count += 5
		if bit_count >= 8:
			bit_count -= 8
			out.append((buffer >> bit_count) & 0xFF)
	return out


static func _normalized(character: String) -> String:
	match character:
		"O":
			return "0"
		"I", "L":
			return "1"
		_:
			return character
