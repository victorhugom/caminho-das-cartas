"""TEMPORARY (M2 void world): generates overview scenarios (whole-map snapshot) for the six Void-world levels."""
import json, os
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "scenarios")
os.makedirs(OUT, exist_ok=True)
LEVELS = {
    "lobby": ("res://levels/lobby.tscn", (974, 650), 0.5),
    "main": ("res://levels/main.tscn", (2800, 2200), 0.3),
    "d1": ("res://levels/dungeons/dungeon_1.tscn", (1000, 800), 0.5),
    "d2": ("res://levels/dungeons/dungeon_2.tscn", (1000, 900), 0.5),
    "d3": ("res://levels/dungeons/dungeon_3.tscn", (1000, 800), 0.5),
    "d4": ("res://levels/dungeons/dungeon_4.tscn", (900, 900), 0.5),
}
for key, (scene, pos, zoom) in LEVELS.items():
    ops = []
    if key != "lobby":
        ops.append({"op": "spawn", "frame": 1, "scene": "res://player/player.tscn", "parent": ".", "name": "Player", "pos": "Vector2(%d, %d)" % pos})
    ops.append({"op": "set", "frame": 2, "node": "/root/Globals", "prop": "camera_zoom", "value": str(zoom)})
    ops.append({"op": "set", "frame": 2, "node": "Player", "prop": "global_position", "value": "Vector2(%d, %d)" % pos})
    spec = {"name": "m2v_overview_" + key, "description": "overview " + key, "scene": scene, "seed": 4242,
            "window": [1920, 1080], "fps": 30, "frames": 40,
            "user_data": {"max_health": 9, "deck": [{"card": "res://cards/configs/card_config_basic_shoot.tres", "quantity": 20}]},
            "inputs": ops, "snapshots": [{"frame": 30, "name": "overview"}],
            "probes": [{"name": "player_pos", "node": "Player", "prop": "global_position"}]}
    json.dump(spec, open(os.path.join(OUT, spec["name"] + ".json"), "w"), indent=1)
print("ok")
