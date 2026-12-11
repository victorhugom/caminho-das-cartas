extends SceneTree
## Stabilisation V0.4 closing: does any OLD stream (forest ambience / music.mp3) sound at start-up? Boots the real main menu and,
## for ~6 s of wall-clock, records every playing AudioStreamPlayer* (path of its stream) the first time it is seen.
## Output: AUDIO_PROBE lines (first-seen ms, node path, stream) + AUDIO_PROBE_RESULT OK|OLD_AUDIO.
const OLD_MARKERS := ["music.mp3", "floresta", "forest", "ambient_old"]
var _t0 := 0
var _seen := {}
var _old := false
var _frames := 0

func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	for old_path in ["res://assets/sounds/music.mp3", "res://assets/sounds/forest_ambient_loop.wav"]:
		print("AUDIO_PROBE_OLD_FILE_EXISTS %s %s" % [old_path, ResourceLoader.exists(old_path)])
	_scan("boot")
	change_scene_to_file("res://gui/menu/main_menu.tscn")

func _process(_delta: float) -> bool:
	_frames += 1
	_scan("f%d" % _frames)
	if Time.get_ticks_msec() - _t0 > 6000:
		print("AUDIO_PROBE_FRAMES ", _frames)
		print("AUDIO_PROBE_RESULT ", "OLD_AUDIO" if _old else "OK")
		quit(1 if _old else 0)
	return false

func _scan(tag: String) -> void:
	_walk(root, tag)

func _walk(n: Node, tag: String) -> void:
	if n is AudioStreamPlayer or n is AudioStreamPlayer2D or n is AudioStreamPlayer3D:
		var playing: bool = n.playing
		var stream: AudioStream = n.stream
		var path := (stream.resource_path if stream.resource_path != "" else "<runtime %s len=%.1fs>" % [stream.get_class(), stream.get_length()]) if stream != null else "(none)"
		if playing and not _seen.has(str(n.get_path()) + path):
			_seen[str(n.get_path()) + path] = true
			print("AUDIO_PROBE t=%dms %s node=%s stream=%s" % [Time.get_ticks_msec() - _t0, tag, n.get_path(), path])
			if stream != null and (is_equal_approx(stream.get_length(), 0.0) == false) and (is_equal_approx(stream.get_length(), 0.0) == false):
				for old_path in ["res://assets/sounds/music.mp3", "res://assets/sounds/forest_ambient_loop.wav"]:
					if ResourceLoader.exists(old_path) and stream == load(old_path):
						_old = true
			for m in OLD_MARKERS:
				if path.to_lower().contains(m):
					_old = true
	for c in n.get_children():
		_walk(c, tag)
