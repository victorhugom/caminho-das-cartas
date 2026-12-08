class_name CardPlaytest
extends RefCounted
## DEBUG-ONLY generic arena for ANY card (Sprint 03): `.\tools\playtest.ps1 -Fresh -Card <id>` (or --card-test=<id> /
## OMDC_CARD_TEST=<id> in a debug build; `-Fire` is the same arena for "fire"). Equips Basic + the card + a comparison
## card and builds the stations of the Fire arena (one target, groups, moving targets, wall, closed room, live Eyes)
## with the card's own range rings and numbers on screen. Mana, cooldown and the cast are the real ones. Nothing here
## puts the card in progression or loot.


static func card_id() -> StringName:
	if FirePlaytest.enabled():
		return &"fire"
	if not OS.is_debug_build():
		return &""
	var env := OS.get_environment("OMDC_CARD_TEST")
	if env != "":
		return StringName(env)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--card-test="):
			return StringName(arg.substr("--card-test=".length()))
	return &""


static func enabled() -> bool:
	return card_id() != &""


## Equips the card and builds the arena around the player. Returns the arena (null if the card is unknown).
static func setup(player: Node2D, explicit_id := &"") -> Node2D:
	var id: StringName = explicit_id if explicit_id != &"" else card_id()
	var def := AbilityTuning.get_def(id)
	if def == null:
		push_error("[CardPlaytest] unknown card '%s' (catalog: %s)" % [id, CardCatalog.ids()])
		return null
	var other := &"earth" if id == &"fire" else &"fire"
	player.debug_equip([&"basic", id, other])
	return FirePlaytest.spawn(player, def)
