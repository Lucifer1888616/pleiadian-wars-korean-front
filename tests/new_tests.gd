extends "res://tests/run_tests.gd"
## A quicker run: the tests of sprites, modes and menu.

func _ready() -> void:
	DB.settings.style = "ps2"
	seed(12345)
	test_animation()
	await test_ai()
	await test_actions()
	test_vehicle_sprites()
	await test_ambient()
	await test_scenery()
	await test_negative_score()
	await test_round_three()
	await test_impacts()
	await test_polish()
	await test_first_person()
	await test_retro()
	await test_modes()
	await test_gamepad_menu()
	await test_campaign_ui()
	await test_menu()
	print("%d checks, %d failures" % [checks, fails])
	get_tree().quit()
