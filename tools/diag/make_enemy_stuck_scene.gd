extends SceneTree
## Gera res://tools/diag/enemy_stuck.tscn (cena-casca do diagnostico) pelo proprio motor.


func _initialize() -> void:
	var node := Node.new()
	node.name = "EnemyStuck"
	node.set_script(load("res://tools/diag/enemy_stuck.gd"))
	var packed := PackedScene.new()
	packed.pack(node)
	print("save=", ResourceSaver.save(packed, "res://tools/diag/enemy_stuck.tscn"))
	quit(0)
