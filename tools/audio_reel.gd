extends Node
## Writes the synthesised audio to WAV files for listening and inspection, and
## reports how long it takes to build. godot --headless --path . res://tools/audio_reel.tscn -- <folder>

func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var t := Time.get_ticks_msec()
	var bank: Dictionary = Sfx.build_bank()
	print("AUDIO effects built in %d ms" % (Time.get_ticks_msec() - t))
	var all := {}
	for name in bank:
		all[name] = bank[name][0]
	for kind in ["tank", "walker", "hover", "saucer"]:
		t = Time.get_ticks_msec()
		all["engine_" + kind] = Sfx.engine_loop(kind)
		print("AUDIO engine %s %d ms" % [kind, Time.get_ticks_msec() - t])
	for kind in ["wind", "snow", "water", "cavern"]:
		t = Time.get_ticks_msec()
		all["amb_" + kind] = Sfx.ambience_loop(kind)
		print("AUDIO ambience %s %d ms" % [kind, Time.get_ticks_msec() - t])
	for theme in ["menu", "north", "south"]:
		t = Time.get_ticks_msec()
		all["music_" + theme] = Sfx.compose(theme)
		print("AUDIO music %s %d ms" % [theme, Time.get_ticks_msec() - t])
	for name in all:
		all[name].save_to_wav(out + "/" + name + ".wav")
	get_tree().quit()
