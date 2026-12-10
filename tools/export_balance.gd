extends SceneTree
## Sprint 12A: writes the REAL balance data (Resources + constants) as JSON for tools/balance/run_12a.mjs. Godot reads the
## resources, the simulator never parses scripts. Run by tools\export-balance.ps1:
##   godot --headless --path <testbed> -s res://tools/export_balance.gd -- --out <file.json>
## Prints `BALANCE_OK` or `BALANCE_ERROR <message>`.


func _props(obj: Object) -> Dictionary:
	var out := {}
	for p in obj.get_property_list():
		if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE == 0 or p["usage"] & PROPERTY_USAGE_STORAGE == 0:
			continue
		var v: Variant = obj.get(p["name"])
		if v is Object or v is Texture2D:
			continue
		out[p["name"]] = _plain(v)
	return out


func _plain(v: Variant) -> Variant:
	match typeof(v):
		TYPE_STRING_NAME:
			return String(v)
		TYPE_COLOR, TYPE_VECTOR2:
			return str(v)
		TYPE_ARRAY:
			return (v as Array).map(func(x: Variant) -> Variant: return _plain(x))
		TYPE_DICTIONARY:
			var d := {}
			for k: Variant in v:
				d[str(k)] = _plain(v[k])
			return d
	return v


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var at := args.find("--out")
	if at < 0 or at + 1 >= args.size():
		print("BALANCE_ERROR missing --out <file.json>")
		quit(1)
		return
	var enemies := {}
	for id in EnemyCatalog.ids():
		var def := EnemyCatalog.get_def(id)
		if def != null:
			enemies[String(id)] = _props(def)
	var encounters := {}
	for id in EncounterCatalog.ids():
		var enc := EncounterCatalog.get_def(id)
		if enc != null:
			encounters[String(id)] = _props(enc)
	var boss: Resource = load("res://enemies/defs/boss_void_shadow.tres")
	var upgrades := {}
	for id in UpgradeCatalog.ids():
		upgrades[String(id)] = {"stat": int(UpgradeCatalog.stat_of(id)), "amount": UpgradeCatalog.amount_of(id)}
	var regions := {}
	for rid: String in WorldMap.REGIONS:
		var layout := RegionLayout.load_file("res://world/layouts/%s.txt" % rid)
		var info: Dictionary = WorldMap.REGIONS[rid]
		regions[rid] = {
			"title": info["title"],
			"kind": info["kind"],
			"encounter": info["encounter"],
			"boss": info.get("boss", false),
			"cards": _plain(layout.cards) if layout != null else {},
			"heals": _plain(layout.heals) if layout != null else {},
			"entrances": _plain(layout.entrances) if layout != null else {},
			"floor_cells": layout.floor_cells().size() if layout != null else 0,
			"scale": layout.scale if layout != null else 1,
		}
	var out := {
		"schema": 1,
		"source": "Resources + constants read by tools/export_balance.gd; never typed by hand",
		"tuning":
		{
			"mana_start": AbilityTuning.MANA_START_CAPACITY,
			"mana_max": AbilityTuning.MANA_MAX_CAPACITY,
			"mana_regen": AbilityTuning.MANA_REGEN_PER_SECOND,
			"mana_orb": AbilityTuning.MANA_ORB_AMOUNT,
			"ultimate_kills": AbilityTuning.ULTIMATE_KILLS_TO_CHARGE,
			"ultimate_duration": AbilityTuning.ULTIMATE_DURATION,
			"hand": AbilityTuning.EQUIPPED_SLOTS,
			"inventory": AbilityTuning.INVENTORY_CAPACITY,
			"shuffle_hp": RunCardState.SHUFFLE_HP_COST,
			"base_health_pv": PlayerBaseStats.MAX_HEALTH,
			"base_damage": AbilityTuning.BASE_DAMAGE,
		},
		"upgrade_cap": _plain(UpgradeCatalog.BONUS_CAP),
		"upgrades": upgrades,
		"enemies": enemies,
		"encounters": encounters,
		"boss": _props(boss) if boss != null else {},
		"regions": regions,
		"main_route": _plain(WorldMap.MAIN),
	}
	var file := FileAccess.open(args[at + 1], FileAccess.WRITE)
	file.store_string(JSON.stringify(out, "\t", true) + "\n")
	file.close()
	print("BALANCE_OK")
	quit(0)
