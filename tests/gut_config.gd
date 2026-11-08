extends Node
## GUT test configuration.

const DOUBLE_STRATEGY := "partial"
const INCLUDE_SUBDIRS := true
const LOG_LEVEL := 1
const SHOULD_EXIT := true
const SHOULD_EXIT_ON_SUCCESS := false

var _gut_config := {
	"dirs": ["res://tests/unit", "res://tests/integration"],
	"double_strategy": DOUBLE_STRATEGY,
	"include_subdirs": INCLUDE_SUBDIRS,
	"log_level": LOG_LEVEL,
	"prefix": "test_",
	"should_exit": SHOULD_EXIT,
	"should_exit_on_success": SHOULD_EXIT_ON_SUCCESS,
	"suffix": ".gd"
}


func get_gut_config() -> Dictionary:
	return _gut_config
