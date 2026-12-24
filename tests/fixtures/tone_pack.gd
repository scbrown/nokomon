extends RefCounted
## Sound packs of plain tones for tests and tools, made here and never kept.

const RATE := 16000


## Name -> seconds. Each name has a pitch of its own.
static func write(folder: String, sounds: Dictionary) -> void:
	for name: String in sounds:
		var path := folder.path_join(name + ".wav")
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_buffer(tone(300 + posmod(name.hash(), 40) * 10, sounds[name]))
		file.close()


## The bytes of a .wav file.
static func tone(pitch: float, seconds: float) -> PackedByteArray:
	var samples := PackedByteArray()
	var count := roundi(seconds * RATE)
	samples.resize(count * 2)
	for index in count:
		samples.encode_s16(index * 2, roundi(sin(TAU * pitch * index / RATE) * 6000.0))
	var head := PackedByteArray()
	head.resize(44)
	for part: Array in [[0, "RIFF"], [8, "WAVEfmt "], [36, "data"]]:
		var letters: PackedByteArray = part[1].to_ascii_buffer()
		for index in letters.size():
			head[part[0] + index] = letters[index]
	head.encode_u32(4, 36 + samples.size())
	head.encode_u32(16, 16)
	head.encode_u16(20, 1)
	head.encode_u16(22, 1)
	head.encode_u32(24, RATE)
	head.encode_u32(28, RATE * 2)
	head.encode_u16(32, 2)
	head.encode_u16(34, 16)
	head.encode_u32(40, samples.size())
	return head + samples
