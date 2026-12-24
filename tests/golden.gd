class_name Golden
extends RefCounted
## Reference data recorded from the original web prototype (see docs/ARCHITECTURE.md).

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string("res://tests/golden/original.json"))
	return _data
