extends SceneTree
## Writes every sound of a finished game as the engine plays it, for compare_sounds.py.
##
##     godot --headless --main-pack build/web/index.pck --script "$PWD/tests/tools/hear_sounds.gd" -- <folder>
##
## A place is played for one and a quarter rounds, so its seam is in it.

const FOLDER := "res://assets/sound/"


func _init() -> void:
	var folder: String = OS.get_cmdline_user_args()[0]
	var count := 0
	for kind in ResourceLoader.list_directory(FOLDER):
		DirAccess.make_dir_recursive_absolute(folder.path_join(kind))
		for file in ResourceLoader.list_directory(FOLDER + kind):
			var stream: AudioStreamWAV = load(FOLDER + kind + file)
			var playback := stream.instantiate_playback()
			playback.start()
			var seconds := stream.get_length()
			if stream.loop_mode != AudioStreamWAV.LOOP_DISABLED:
				seconds = 1.25 * stream.loop_end / stream.mix_rate
			var samples := PackedFloat32Array()
			for frame in playback.mix_audio(1.0, int(seconds * AudioServer.get_mix_rate())):
				samples.append(frame.x)
			var target := FileAccess.open(folder.path_join(kind + file.get_basename() + ".f32"), FileAccess.WRITE)
			target.store_buffer(samples.to_byte_array())
			target.close()
			count += 1
	print("heard %d sounds at %d Hz" % [count, AudioServer.get_mix_rate()])
	quit()
