extends SceneTree
## One-shot (Sprint 04): points the ProjectileConfig of the existing shot cards at their V2.2 strips. Run through Godot
## (ResourceSaver keeps the uid), then copy the .tres back. Usage: -s res://tools/set_projectile_art.gd

const ART := {
	"basic_projectile": "res://assets/props/projectile/basic_v02",
	"water_projectile": "res://assets/props/projectile/water_v02",
	"air_projectile": "res://assets/props/projectile/air_v02",
}


func _initialize() -> void:
	for file: String in ART:
		var path := "res://player/projectile/playerProjectile/%s.tres" % file
		var uid := ResourceLoader.get_resource_uid(path)
		var config := load(path) as ProjectileConfig
		config.art_dir = ART[file]
		var code := ResourceSaver.save(config, path)
		if uid != ResourceUID.INVALID_ID:
			ResourceSaver.set_uid(path, uid)  # keep the uid other resources point at
		print("SAVE ", path, " -> ", code, " uid ", ResourceUID.id_to_text(uid))
	quit(0)
