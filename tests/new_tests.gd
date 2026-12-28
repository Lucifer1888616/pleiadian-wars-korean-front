extends "res://tests/run_tests.gd"
## A quicker run: only the menu tests.

func _ready() -> void:
	DB.settings.style = "ps2"
	seed(12345)
	await test_gamepad_menu()
	await test_campaign_ui()
	await test_menu()
	print("%d checks, %d failures" % [checks, fails])
	get_tree().quit()
