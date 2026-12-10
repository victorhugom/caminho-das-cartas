class_name MenuFlow
extends RefCounted
## Integracao do menu com os sistemas REAIS do jogo (perfil permanente, cena inicial). Sem interface: so regras e acoes,
## para que sejam testaveis e para que exista um unico lugar que inicia uma jornada.
## Modelo de save do OMDC: o progresso persistente e o PERFIL (colecao, cartas unicas, melhorias); as jornadas (runs)
## nao
## sao salvas no meio. Logo: Continuar = entrar no jogo com o perfil existente; Novo jogo = jornada com perfil zerado.

const FIRST_SCENE := "res://levels/lobby.tscn"  # a introducao/despertar existente do projeto (nenhuma cutscene nova)


## Continuar so existe com progresso real no perfil carregado (perfil de versao futura = somente leitura = sem
## progresso).
static func can_continue(profile: PlayerProfile) -> bool:
	return profile != null and profile.has_progression()


## Novo jogo sobrescreve algo? Entao o menu confirma antes.
static func needs_overwrite_confirmation(profile: PlayerProfile) -> bool:
	return can_continue(profile)


## Zera o progresso mantendo uma copia (`profile.reset-<carimbo>.json`, ver ProfileStore.reset_progress). So chamar
## depois
## da confirmacao. Devolve true se o perfil novo ficou ativo.
static func begin_new_profile() -> bool:
	if Globals.profile_store.read_only:
		return false  # arquivo de versao futura: nunca sobrescrever
	Globals.profile = Globals.profile_store.reset_progress()
	Globals.run = null
	return true


## Troca para a primeira cena do jogo pela tela de carregamento existente (a mesma do botao "Iniciar" antigo).
static func enter_game(tree: SceneTree) -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	Globals.next_scence_path = FIRST_SCENE
	tree.change_scene_to_packed(Globals.loading_screen)
