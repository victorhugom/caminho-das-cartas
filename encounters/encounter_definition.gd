class_name EncounterDefinition
extends Resource
## Um encontro finito (Sprint 09C), como CardDefinition/EnemyDefinition: TUDO que o level design ajusta e nada de
## codigo.
## Criar/editar: .\tools\edit-encounter.ps1 (ver docs/level-design.md). Valores provisorios (nao e balanceamento).

enum Activation { ENTER, MANUAL }
enum Reward { NONE, CARD, MANA_ORB, HEAL, UPGRADE }

@export var id: StringName = &""
@export var title := ""
## EnemyDefinition id -> quantidade. O total e o ORCAMENTO do encontro: nunca se gera mais que isso.
@export var budget: Dictionary = {}
## maximo de inimigos vivos ao mesmo tempo
@export_range(1, 40) var max_alive := 1
## segundos entre um aparecimento e o seguinte (com vaga); o primeiro lote sai na ativacao
@export_range(0.2, 30.0) var spawn_interval := 2.0
## quantos aparecem de imediato na ativacao (limitado por max_alive)
@export_range(1, 40) var first_wave := 1
## ordem de INTRODUCAO das variantes: cada id aparece pela primeira vez nesta ordem; o resto e sorteado (semente fixa)
@export var intro_order: Array[String] = []
## id -> quantos inimigos ja precisam ter aparecido antes da primeira aparicao deste id (apresentacao calma do Xama)
@export var intro_after: Dictionary = {}
## id -> maximo vivo ao mesmo tempo (evita concentrar os Xamas e as variantes mais fortes)
@export var max_alive_per_id: Dictionary = {}
@export var activation: Activation = Activation.ENTER
## RC2 (semi-open exploration): the region is POPULATED from the start and extra waves arrive over time (seeded, capped by
## `max_alive` and by the finite budget); no trigger to cross, no exits locked by the fight. false = the old trigger-based
## encounter (special encounters only).
@export var ambient := true
## ambient: share of the budget that is already standing in the region when the player arrives
@export_range(0.1, 1.0) var initial_share := 0.5
@export_range(0.0, 10.0) var activation_delay := 1.0
## tempo de aviso (circulo no chao) antes de o inimigo existir
@export_range(0.2, 3.0) var telegraph_seconds := 0.9
## distancia minima ate o jogador para um ponto de spawn valer
@export_range(48.0, 600.0) var min_spawn_distance := 160.0
## recompensa unica ao concluir: tipo + valor ("fire" para CARD, "2" para HEAL)
@export var reward: Reward = Reward.NONE
@export var reward_value := ""
## o encontro tranca as saidas enquanto ativo
@export var locks_exits := true
## semente da ordem sorteada (determinismo: a mesma configuracao gera a mesma ordem)
@export var seed_value := 1


func total() -> int:
	var sum := 0
	for key: Variant in budget:
		sum += int(budget[key])
	return sum


func count_of(enemy_id: String) -> int:
	return int(budget.get(enemy_id, 0))


## Lista de problemas de configuracao (vazia = valido). Usada pelo catalogo, pelo teste generico e pela ferramenta.
func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if id == &"" or not RegEx.create_from_string("^[a-z][a-z0-9_]{1,31}$").search(String(id)):
		out.append("id invalido (lower_snake_case, 2-32)")
	if budget.is_empty() or total() <= 0:
		out.append("orcamento vazio")
	for key: Variant in budget:
		if EnemyCatalog.get_def(StringName(str(key))) == null:
			out.append("inimigo desconhecido no orcamento: %s" % str(key))
		if int(budget[key]) < 0:
			out.append("quantidade negativa: %s" % str(key))
	if max_alive > maxi(total(), 1):
		out.append("max_alive maior que o orcamento total")
	if first_wave > max_alive:
		out.append("first_wave maior que max_alive")
	for entry in intro_order:
		if not budget.has(entry):
			out.append("intro_order cita um inimigo fora do orcamento: %s" % entry)
	for key: Variant in intro_after:
		if not budget.has(key):
			out.append("intro_after cita um inimigo fora do orcamento: %s" % str(key))
	for key: Variant in max_alive_per_id:
		if not budget.has(key) or int(max_alive_per_id[key]) < 1:
			out.append("max_alive_per_id invalido: %s" % str(key))
	if reward == Reward.CARD and not CardCatalog.has(StringName(reward_value)):
		out.append("recompensa de carta desconhecida: %s" % reward_value)
	if reward == Reward.UPGRADE and not UpgradeCatalog.has(StringName(reward_value)):
		out.append("recompensa de melhoria desconhecida: %s" % reward_value)
	if reward == Reward.HEAL and int(reward_value) <= 0:
		out.append("recompensa de cura precisa de um valor positivo")
	return out
