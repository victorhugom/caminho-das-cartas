extends SceneTree
## Smoke test of the PACKAGED game (Stabilisation V0.4): the Void World needs data that is NOT a Godot resource (the ASCII
## plans in world/layouts/*.txt). An export that omits them boots fine but no region can be built. Run by
## `check_export.ps1 -Boot`:   godot --headless --main-pack <check.pck> -s res://world/world_smoke.gd
## Prints `WORLD_SMOKE_OK <n>` or `WORLD_SMOKE_FAIL <reason>`; exit code 0 / 1. Nothing in the game references this script.

## Ids written out (the WorldMap script needs the Globals autoload, which a `-s` script cannot compile against).
const REGIONS: Array[String] = [
	"01_despertar",
	"02_primeiro_contato",
	"03_descoberta",
	"04_travessia",
	"05_corrupcao",
	"06_encontro",
	"d_desafio",
	"s_santuario",
	"x_segredo",
]


func _initialize() -> void:
	var problems := PackedStringArray()
	var layout_script: GDScript = load("res://world/region_layout.gd")
	for id in REGIONS:
		var layout = layout_script.call("load_file", "res://world/layouts/%s.txt" % id)
		if layout == null or layout.rows.is_empty():
			problems.append("%s: layout missing or empty inside the package" % id)
	for message in problems:
		print("WORLD_SMOKE_FAIL ", message)
	if problems.is_empty():
		print("WORLD_SMOKE_OK ", REGIONS.size())
	quit(0 if problems.is_empty() else 1)
