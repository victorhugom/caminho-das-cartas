extends Node
## Save V0.5 evidence: runs the REAL flow (Globals autoload, default profile path, CardReward, MenuFlow) inside an isolated
## user:// and prints a transcript: boot, discovery, Continue, Novo jogo, files on disk. Run through
## tools/diag/save_flow_probe.ps1 (isolated APPDATA). Never touches the player's real folder.


func _log(msg: String) -> void:
	print("SAVE_FLOW %s" % msg)


func _files() -> String:
	var out: Array[String] = []
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with("profile"):
			out.append("%s(%d B)" % [f, FileAccess.get_file_as_bytes("user://" + f).size()])
	return ", ".join(out)


func _state(tag: String) -> void:
	var p := Globals.current_profile()
	_log(
		(
			"%s | collection=%s | found=%s consumed=%s | can_continue=%s | start_mode=%s | run_cards=%s | files: %s"
			% [
				tag,
				p.collection_ids(),
				p.found,
				p.consumed,
				MenuFlow.can_continue(p),
				"REAL" if Globals.start_mode == Globals.StartMode.REAL_COLLECTION else "DEV_DECK",
				_cards(),
				_files()
			]
		)
	)


func _cards() -> Array:
	var b := Globals.starting_build()
	var out: Array = []
	for id in b["hand"]:
		if id != &"":
			out.append(id)
	out.append_array(b["reserve"])
	return out


func _ready() -> void:
	_log("user_dir=%s" % OS.get_user_data_dir())
	_log("debug_build=%s dev_deck_default=%s" % [OS.is_debug_build(), Globals._dev_deck_default()])
	_state("1 boot sem save")
	CardReward.unlock(&"fire", "probe_fire")
	CardReward.find_single_use(&"upg_arcane_1", "probe_orb")
	_state("2 descobriu fire + achou upg_arcane_1")
	Globals.profile = null  # simulates closing/reopening the game: reload from disk
	Globals.profile_store = ProfileStore.new(ProfileStore.DEFAULT_PATH)
	_state("3 Continuar (recarregado do disco)")
	_log("needs_confirmation=%s" % MenuFlow.needs_overwrite_confirmation(Globals.current_profile()))
	MenuFlow.begin_new_profile()
	_state("4 Novo jogo (apos confirmar)")
	CardReward.unlock(&"fire", "probe_fire")
	_state("5 fire descoberta de novo na nova campanha")
	var bad := false
	if not Globals.current_profile().has_card(&"fire") or Globals.current_profile().has_card(&"water"):
		bad = true
	print("SAVE_FLOW_RESULT %s" % ("FAIL" if bad else "OK"))
	get_tree().quit(1 if bad else 0)
