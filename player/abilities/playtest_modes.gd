class_name PlaytestModes
extends RefCounted
## Escolhe o ambiente de playtest de depuracao ativo (um por execucao, so em build de debug):
## -Environment (Sprint 08) e -Enemy (Sprint 09A) valem em qualquer cena, -Ui (Sprint 07), -Fire / -Card <id> (cartas).


## Chamado pelo Player ao entrar na cena. As arenas de cartas e de UI so valem em cenas com habilidades.
static func setup(player: Player) -> void:
	if EnvironmentPlaytest.enabled():
		EnvironmentPlaytest.setup(player)
	if EnemyPlaytest.enabled():
		EnemyPlaytest.setup(player)
	if WorldPlaytest.enabled():
		WorldPlaytest.setup(player)  # Sprint 09C: percurso do Mundo do Vazio (debug)
	if not player.abilities_enabled():
		return
	if UiPlaytest.enabled():
		UiPlaytest.setup(player)
	elif CardPlaytest.enabled():
		CardPlaytest.setup(player)
