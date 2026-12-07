class_name UpgradePlaytest
extends RefCounted
## DEBUG-ONLY controlled environment for the upgrade cards (M4.4): `tools\playtest.ps1 -Upgrades` (or `--upgrade-test`
## / OMDC_UPGRADE_TEST=1 in a debug build) puts the three cards next to the player in the first scene with abilities,
## so the whole cycle (pick up, equip, hold, die/win, new journey) can be tried without walking the world. It exists
## only in debug builds, spawns nothing in production scenes on disk and never touches a .tscn. A card already found or
## used by the profile is not spawned again (the one-time rule is the real one).

const CARD_SCENE := preload("res://inventory/pickable_items/pickableCard.tscn")
const OFFSETS := [Vector2(-70, -60), Vector2(0, -80), Vector2(70, -60)]


static func enabled() -> bool:
	if not OS.is_debug_build():
		return false
	return OS.get_environment("OMDC_UPGRADE_TEST") == "1" or OS.get_cmdline_user_args().has("--upgrade-test")


static func spawn(player: Node2D) -> int:
	var profile := Globals.current_profile()
	var spawned := 0
	for i in UpgradeCatalog.ids().size():
		var id := UpgradeCatalog.ids()[i]
		if profile.is_found(id) or profile.is_consumed(id):
			continue
		var pickable := CARD_SCENE.instantiate() as PickableCard
		pickable.name = "PlaytestUpgrade_%s" % id
		pickable.item_id = "PLAYTEST_%s" % id
		pickable.single_use_id = id
		pickable.position = player.position + OFFSETS[i]
		player.get_parent().add_child.call_deferred(pickable)
		spawned += 1
	return spawned
