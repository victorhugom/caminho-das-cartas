extends SceneTree
## Grava enemies/defs/boss_void_shadow.tres com os padroes de BossDefinition (ResourceSaver; o .tres
## nunca e escrito como
## texto). Uso (copia espelho do projeto): godot --headless --path <espelho> -s res://tools/boss/save_boss_def.gd
## Depois copie o .tres para o projeto. Valores = os padroes do script (provisorios; Sprint 12 balanceia).


func _init() -> void:
	var def := BossDefinition.new()
	var problems := def.problems()
	if not problems.is_empty():
		print("BOSS_ERROR ", ", ".join(problems))
		quit(1)
		return
	var err := ResourceSaver.save(def, "res://enemies/defs/boss_void_shadow.tres")
	print("BOSS_SAVE ", err)
	quit(0 if err == OK else 1)
