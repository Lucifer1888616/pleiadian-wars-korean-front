extends "res://tests/run_tests.gd"
## Only the tests for the retro look, the newer modes and the conquest run.

func _ready() -> void:
	DB.settings.style = "ps2"
	seed(12345)
	await test_retro()
	await test_modes()
	await test_run()
	print("%d checks, %d failures" % [checks, fails])
	get_tree().quit()
