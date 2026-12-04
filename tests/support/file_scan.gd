## Read-only helper used by the integrity tests. Never writes or modifies project files.
extends RefCounted

## Directories that are not part of the game itself.
const EXCLUDED_DIRS: PackedStringArray = [
	"res://.godot",
	"res://addons",
	"res://tests",
	"res://.git",
]


## Recursively lists every file under `root` whose name ends with one of `extensions`
## (e.g. [".gd"]), skipping EXCLUDED_DIRS. Result is sorted for deterministic output.
static func list_files(root: String, extensions: PackedStringArray) -> PackedStringArray:
	var found := PackedStringArray()
	_scan(root, extensions, found)
	found.sort()
	return found


static func _scan(dir_path: String, extensions: PackedStringArray, out: PackedStringArray) -> void:
	if dir_path in EXCLUDED_DIRS:
		return
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		var full := dir_path.path_join(entry)
		if dir.current_is_dir():
			if not entry.begins_with("."):
				_scan(full, extensions, out)
		else:
			for ext in extensions:
				if entry.ends_with(ext):
					out.append(full)
					break
		entry = dir.get_next()
	dir.list_dir_end()
