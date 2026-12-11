class_name ProfileStore
extends RefCounted
## File I/O of the permanent profile (M4.1): safe save, backup, corruption recovery, migration, reset.
## JSON in `user://profile.json` (no embedded script can run; every field is validated). Paths are injectable so
## tests never touch the player's real files. A file is NEVER deleted: a corrupt one is renamed (quarantine), a
## reset keeps a copy.
##
## Save order (a crash at any step leaves a loadable file): write `.tmp` -> read it back and validate -> copy the
## current file to `.bak` -> replace the current file by the `.tmp`.

enum Status {
	NEW,  ## no file: a fresh profile (not written until the first change)
	LOADED,
	RECOVERED_FROM_BACKUP,  ## main file unreadable, `.bak` was fine
	CORRUPT_RESET,  ## main and backup unreadable: quarantined, fresh profile
	FUTURE_VERSION,  ## written by a newer game: read-only, the file is left untouched
}

const DEFAULT_PATH := "user://profile.json"
const LEGACY_FILES: Array[String] = ["user://inventory_data.tres", "user://user_data.tres"]

var path := DEFAULT_PATH
var legacy_dir := "user://legacy_backup"
## true when the file came from a newer game: `save` refuses so nothing is overwritten
var read_only := false
var last_status := Status.NEW
var last_message := ""
## Version steps for `PlayerProfile.migrate` (tests inject their own table)
var migration_steps := {}
## Test hook: a step name ("write_tmp", "verify", "backup", "replace") that must fail once reached
var fail_step := ""
## Overridable clock for quarantine/reset file names (deterministic tests)
var stamp_provider := Callable()


func _init(profile_path := DEFAULT_PATH) -> void:
	path = profile_path


func load_profile() -> PlayerProfile:
	read_only = false
	last_message = ""
	var main_exists := FileAccess.file_exists(path)
	var backup_exists := FileAccess.file_exists(_bak())
	if not main_exists and not backup_exists:
		last_status = Status.NEW
		return PlayerProfile.create_new()
	if main_exists:
		var main_result := _read(path)
		if main_result.get("future", false):
			read_only = true
			last_status = Status.FUTURE_VERSION
			last_message = "profile written by a newer game version: read-only, not modified"
			return PlayerProfile.create_new()
		if main_result.has("profile"):
			last_status = Status.LOADED
			return main_result["profile"] as PlayerProfile
	# main missing or unreadable: the backup is the next truth
	var recovered_from := "missing" if not main_exists else "unreadable"
	if main_exists:
		_quarantine(path)
	if backup_exists:
		var bak_result := _read(_bak())
		if bak_result.has("profile"):
			last_status = Status.RECOVERED_FROM_BACKUP
			last_message = "profile.json %s: recovered from profile.json.bak" % recovered_from
			var recovered := bak_result["profile"] as PlayerProfile
			save(recovered)
			return recovered
		_quarantine(_bak())
	last_status = Status.CORRUPT_RESET
	last_message = "profile unreadable and no valid backup: quarantined, starting a new profile"
	var fresh := PlayerProfile.create_new()
	save(fresh)
	return fresh


## OK or an Error code. On any failure the previous main file is intact.
func save(profile: PlayerProfile) -> Error:
	if read_only:
		last_message = "read-only profile (newer version): not saved"
		return ERR_LOCKED
	var text := JSON.stringify(profile.to_dict(), "\t")
	var steps: Array[Callable] = [_prepare_folder, _write_tmp.bind(text), _verify_tmp, _backup_current, _replace_main]
	var labels: Array[String] = [
		"could not create the profile folder",
		"could not write the temporary file",
		"the temporary file did not validate",
		"could not back up the current file",
		"could not replace the profile file",
	]
	for i in steps.size():
		var failure: Error = steps[i].call()
		if failure != OK:
			return _abort(labels[i], failure)
	last_message = ""
	return OK


func _prepare_folder() -> Error:
	var dir := path.get_base_dir()
	if DirAccess.dir_exists_absolute(dir):
		return OK
	return DirAccess.make_dir_recursive_absolute(dir)


func _write_tmp(text: String) -> Error:
	var failure := _fault("write_tmp")
	if failure != OK:
		return failure
	var tmp_file := FileAccess.open(_tmp(), FileAccess.WRITE)
	if tmp_file == null:
		return FileAccess.get_open_error()
	tmp_file.store_string(text)
	failure = tmp_file.get_error()
	tmp_file.close()
	return failure


func _verify_tmp() -> Error:
	var failure := _fault("verify")
	if failure == OK and not _read(_tmp()).has("profile"):
		failure = ERR_FILE_CORRUPT
	return failure


func _backup_current() -> Error:
	if not FileAccess.file_exists(path):
		return OK
	var failure := _fault("backup")
	if failure == OK:
		failure = DirAccess.copy_absolute(path, _bak())
	return failure


func _replace_main() -> Error:
	var failure := _fault("replace")
	if failure == OK:
		failure = _replace(_tmp(), path)
	return failure


## Keeps a copy (`profile.reset-<stamp>.json`, never overwriting an earlier one) and starts over. Returns the new
## profile. Save V0.5: the backup is realigned with the new campaign. `save` backs the previous file up, so right after
## a reset `.bak` would hold the ARCHIVED campaign, and a later corruption of the main file would silently resurrect it
## (every card unlocked again). The archived campaign stays safe in the reset copy.
func reset_progress() -> PlayerProfile:
	read_only = false
	if FileAccess.file_exists(path):
		var archive := _sibling("profile.reset-%s.json" % _stamp())
		var n := 1
		while FileAccess.file_exists(archive):
			n += 1
			archive = _sibling("profile.reset-%s-%d.json" % [_stamp(), n])
		DirAccess.copy_absolute(path, archive)
	var fresh := PlayerProfile.create_new()
	if save(fresh) == OK and FileAccess.file_exists(_bak()):
		DirAccess.copy_absolute(path, _bak())
	return fresh


## Copies the legacy files (`inventory_data.tres`, `user_data.tres`) to `legacy_dir` ONCE. The originals stay in place
## and are no longer read by the game; existing backups are never overwritten. Returns the files copied now.
func backup_legacy(source_files: Array[String] = LEGACY_FILES) -> Array[String]:
	var copied: Array[String] = []
	for source in source_files:
		if not FileAccess.file_exists(source):
			continue
		if not DirAccess.dir_exists_absolute(legacy_dir):
			DirAccess.make_dir_recursive_absolute(legacy_dir)
		var target := legacy_dir.path_join(source.get_file())
		if FileAccess.file_exists(target):
			continue
		if DirAccess.copy_absolute(source, target) == OK:
			copied.append(source.get_file())
	return copied


func _read(file_path: String) -> Dictionary:
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		return {}
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {}
	var data := json.data as Dictionary
	if int(data.get("profile_version", -1)) > PlayerProfile.CURRENT_VERSION:
		return {"future": true}
	data = PlayerProfile.migrate(data, migration_steps)
	if data.is_empty():
		return {}
	var profile := PlayerProfile.from_dict(data)
	if profile == null:
		return {}
	for item in profile.dropped:
		push_warning("ProfileStore: dropped from the profile: %s" % item)
	return {"profile": profile}


func _quarantine(file_path: String) -> void:
	if not FileAccess.file_exists(file_path):
		return
	var name := "profile.corrupt-%s.json" % _stamp()
	var target := _sibling(name)
	var n := 1
	while FileAccess.file_exists(target):
		n += 1
		target = _sibling("profile.corrupt-%s-%d.json" % [_stamp(), n])
	DirAccess.rename_absolute(file_path, target)


func _replace(from_path: String, to_path: String) -> Error:
	var err := DirAccess.rename_absolute(from_path, to_path)
	if err == OK:
		return OK
	# some platforms refuse to rename over an existing file: the backup (made just before) covers the gap
	if FileAccess.file_exists(to_path):
		DirAccess.remove_absolute(to_path)
	err = DirAccess.rename_absolute(from_path, to_path)
	if err != OK and FileAccess.file_exists(_bak()):
		DirAccess.copy_absolute(_bak(), to_path)
	return err


func _abort(message: String, err: Error) -> Error:
	if FileAccess.file_exists(_tmp()):
		DirAccess.remove_absolute(_tmp())
	last_message = "%s (%s)" % [message, error_string(err)]
	push_warning("ProfileStore: %s" % last_message)
	return err


func _fault(step: String) -> Error:
	if fail_step == step:
		return ERR_FILE_CANT_WRITE
	return OK


func _stamp() -> String:
	if stamp_provider.is_valid():
		return str(stamp_provider.call())
	return Time.get_datetime_string_from_system().replace(":", "-")


func _bak() -> String:
	return path + ".bak"


func _tmp() -> String:
	return path + ".tmp"


func _sibling(file_name: String) -> String:
	return path.get_base_dir().path_join(file_name)
