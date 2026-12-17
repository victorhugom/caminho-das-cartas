extends SceneTree
## Generates res://tools/diag/enemy_tier_audit.tscn (shell scene of the diagnostic) with the engine itself.


func _initialize() -> void:
	var node := Node.new()
	node.name = "EnemyTierAudit"
	node.set_script(load("res://tools/diag/enemy_tier_audit.gd"))
	var packed := PackedScene.new()
	packed.pack(node)
	print("save=", ResourceSaver.save(packed, "res://tools/diag/enemy_tier_audit.tscn"))
	quit(0)
