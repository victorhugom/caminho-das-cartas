extends SceneTree
## Gera res://tools/diag/nav_reach.tscn (cena-casca: os autoloads so existem quando ha uma cena principal).


func _initialize() -> void:
	var node := Node.new()
	node.name = "NavReach"
	node.set_script(load("res://tools/diag/nav_reach.gd"))
	var packed := PackedScene.new()
	packed.pack(node)
	print("save=", ResourceSaver.save(packed, "res://tools/diag/nav_reach.tscn"))
	quit(0)
