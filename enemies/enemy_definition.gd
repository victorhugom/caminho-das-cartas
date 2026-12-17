class_name EnemyDefinition
extends Resource
## Sprint 09A: UMA variante de inimigo basico como DADO (`enemies/defs/<id>.tres`), no mesmo espirito do CardDefinition.
## A IA continua sendo a dos scripts existentes (EnemyEye / EnemyTriEye): a definicao so troca numeros, arte e o
## "comportamento de ataque" entre os que o script ja sabe fazer. Variante nova = um .tres (tools/new-enemy.ps1).
## Todos os numeros fora do tier 1 sao PROVISORIOS (balanceamento definitivo e outra sprint).

## SUPORTE (Sprint 09B, Xama): nao ataca; encanta aliados (EnemyBuffs). Sempre no fim: os valores sao gravados
## nos .tres.
enum Attack { STRAIGHT, HOMING, MELEE, SUPPORT }

const FAMILIES: Array[StringName] = [&"eye", &"melee", &"xama"]

@export var id: StringName
@export var display_name := ""
## "eye" (Olhinho, a distancia), "melee" (Porradeirinho, corpo a corpo) ou "xama" (suporte)
@export var family: StringName = &"eye"
## 1 = comum (arte e numeros originais), 2 e 3 = mais perigosos
@export_range(1, 3) var tier := 1
## cena base reutilizada (ela carrega IA, animacoes, colisoes): a variante nunca copia scripts
@export_file("*.tscn") var scene_path := ""
@export_group("Corpo")
@export_range(1, 99) var max_health := 3
## multiplica a velocidade da cena base (1.0 = original). A velocidade da cena e inteira: o resultado e arredondado.
@export_range(0.1, 3.0) var speed_scale := 1.0
## multiplica o alcance de perseguicao da cena base (1.0 = original)
@export_range(0.1, 3.0) var chase_range_scale := 1.0
@export_group("Ataque")
@export var attack_behavior: Attack = Attack.STRAIGHT
## dano por golpe (melee) ou por projetil (eye), em PV. A vida do jogador e inteira (1 PV), mas `Health.apply_damage`
## ja acumula o resto fracionario (o que as cartas usam): 1.3 de dano = 1, 1, 2, 1, 1, 2... (media 1.3).
@export_range(0.1, 9.0, 0.1) var damage := 1.0
## referencia de projeto (% do dano original), so informativa
@export var damage_reference_percent := 100
## pausa entre o fim de um ataque e o proximo, em segundos (0.3 = o valor original do Olhinho)
@export_range(0.0, 5.0) var attack_cooldown := 0.3
## antecipacao: o inimigo "carrega" (luz + brilho + parada) antes de atirar. 0 = sem antecipacao (original)
@export_range(0.0, 2.0) var telegraph_seconds := 0.0
## quantos pulsos de brilho na antecipacao (a leitura nao depende so da cor: ritmo e intensidade)
@export_range(1, 4) var telegraph_pulses := 1
@export_group("Projetil (eye)")
@export_range(1, 9) var projectile_count := 1
## segundos entre os projeteis de uma rajada
@export_range(0.0, 1.0) var burst_interval := 0.0
## abertura em graus do leque inicial da rajada (0 = todos na mesma direcao)
@export_range(0.0, 90.0) var burst_spread_degrees := 0.0
@export var projectile_speed := 180.0
## escala do projetil (os teleguiados sao um pouco maiores: leitura e identidade propria)
@export_range(0.5, 3.0) var projectile_scale := 1.0
## teleguiado: velocidade angular maxima (graus/s). 0 = nao teleguia
@export_range(0.0, 360.0) var homing_turn_degrees := 0.0
## teleguiado: tempo de vida em segundos (0 = padrao da cena do projetil, 5 s)
@export_range(0.0, 10.0) var projectile_lifetime := 0.0
## teleguiado: segundos de voo reto antes de comecar a curvar (da tempo de ler o tiro)
@export_range(0.0, 2.0) var homing_delay := 0.0
@export_group("Suporte (xama)")
## raio de influencia (px): aliados dentro dele recebem o encantamento
@export_range(16.0, 512.0) var support_radius := 128.0
## +25% = 0.25: multiplica o dano dos aliados (projeteis NOVOS e golpes; o dano base nunca muda)
@export_range(0.0, 3.0) var support_damage_bonus := 0.25
@export_range(0.0, 3.0) var support_speed_bonus := 0.2
## duracao do encantamento (s); reaplicar so renova, nunca soma
@export_range(0.5, 30.0) var support_duration := 5.0
## espera entre conjuracoes (s)
@export_range(0.5, 60.0) var support_cooldown := 8.0
## indice do quadro da animacao de conjuracao em que o encantamento e liberado (uma vez por conjuracao)
@export_range(0, 9) var support_cast_frame := 5
## o Xama tenta ficar a pelo menos esta distancia (px) do jogador...
@export_range(0.0, 400.0) var keep_distance := 150.0
## ...mas so recua por este tempo (s) seguidos; depois para e fica acessivel por `hold_seconds`
@export_range(0.5, 10.0) var retreat_seconds := 3.0
@export_range(0.5, 20.0) var hold_seconds := 4.0
## sozinho, fica num raio (px) do ponto onde nasceu
@export_range(16.0, 400.0) var leash_radius := 96.0
@export var support_color := Color(0.45, 1.0, 0.55)
@export_group("Visual")
## folha de sprites ja recolorida (mesmo layout da original). null = a arte da cena base
@export var sprite_sheet: Texture2D
@export var projectile_sheet: Texture2D
## Aura dos tiers Medium/Advanced (Sprint 09B): atlas de 12 quadros 64x64 por camada. Basic = sem aura (null)
@export var aura_back: Texture2D
@export var aura_front: Texture2D
## centro da aura em relacao aos pes do inimigo (px) e escala
@export var aura_offset := Vector2(0, -18)
@export_range(0.25, 2.0) var aura_scale := 1.0
@export var light_color := Color(0.999987, 0.335532, 0.269612)
## RC12 (readability of the tiers): the enemy's own light grows with the tier so the stronger variants read at the player's
## zoom under any region tint (the approved Medium aura is only a few sparks per frame). 1.0 = the scene's light (tier 1).
@export_range(0.5, 4.0) var light_energy_scale := 1.0
@export_range(0.5, 4.0) var light_size_scale := 1.0
## cor do clarao do projetil (so teleguiados)
@export var projectile_glow := Color(0.868705, 0.310027, 0.660086)
@export_multiline var note := ""

const SPEED_PROPERTY := &"speed"


## true se esta variante reproduz exatamente a cena original (tier 1): nada precisa ser trocado
func is_original() -> bool:
	return tier == 1 and attack_behavior != Attack.HOMING and aura_back == null and aura_front == null


## Aplicada pelos scripts de inimigo em `_ready`, ANTES de a barra de vida ler a vida. So toca em dados.
func apply(enemy: Node) -> void:
	var health := enemy.get_node_or_null("Health") as Health
	if health != null:
		health.max_health = max_health
		health.current_health = max_health
	if SPEED_PROPERTY in enemy:
		enemy.set(SPEED_PROPERTY, roundi(float(enemy.get(SPEED_PROPERTY)) * speed_scale))
	if &"tracking_distance" in enemy:
		enemy.set(&"tracking_distance", roundi(float(enemy.get(&"tracking_distance")) * chase_range_scale))
	var sprite := enemy.get_node_or_null("Sprite2D") as Sprite2D
	if sprite != null and sprite_sheet != null:
		sprite.texture = sprite_sheet
	var light := enemy.get_node_or_null("PointLight2D") as PointLight2D
	if light != null:
		light.color = light_color
		light.energy *= light_energy_scale  # enemy scripts cache the energy AFTER apply (their telegraph pulses return to it)
		light.scale *= light_size_scale
	var melee := enemy.get_node_or_null("MeleeCollisionBox") as MeleeCollisionBox
	if melee != null and attack_behavior == Attack.MELEE:
		melee.damage_amount = damage
	if enemy is Node2D:
		EnemyAura.attach(enemy as Node2D, self)


## Encantamento que este inimigo aplica (SUPPORT)
func make_buff_spec() -> EnemyBuffSpec:
	return EnemyBuffSpec.make(
		&"xama_enchant", support_damage_bonus, support_speed_bonus, support_duration, support_color
	)


## Config do projetil deste inimigo (a base tem o dano original; textura e dano vem da definicao).
func make_projectile_config(base: ProjectileConfig) -> ProjectileConfig:
	var config := base.duplicate() as ProjectileConfig
	config.damage = maxi(roundi(damage), 1)  # o dano real (fracionario) vai por Shooter.damage_override
	if projectile_sheet != null:
		config.projectileTexture = projectile_sheet
	return config


## Lista de problemas de configuracao (vazia = valida). Usada pela ferramenta de edicao e pelo teste generico.
func problems() -> Array[String]:
	var out: Array[String] = []
	if String(id) == "" or not String(id).is_valid_identifier():
		out.append("id invalido: '%s'" % id)
	if not FAMILIES.has(family):
		out.append("familia desconhecida: '%s'" % family)
	if scene_path == "" or not ResourceLoader.exists(scene_path):
		out.append("cena base inexistente: '%s'" % scene_path)
	if family == &"melee" and attack_behavior != Attack.MELEE:
		out.append("melee precisa de attack_behavior MELEE")
	if family == &"eye" and attack_behavior == Attack.MELEE:
		out.append("eye nao tem ataque MELEE")
	if family == &"xama" and attack_behavior != Attack.SUPPORT:
		out.append("xama precisa de attack_behavior SUPPORT")
	if family != &"xama" and attack_behavior == Attack.SUPPORT:
		out.append("so o xama tem ataque SUPPORT")
	if attack_behavior == Attack.SUPPORT and support_cooldown < support_duration * 0.5:
		out.append("support_cooldown muito curto para a duracao (encantamentos nao acumulam)")
	if attack_behavior == Attack.HOMING:
		if homing_turn_degrees <= 0.0:
			out.append("teleguiado precisa de homing_turn_degrees > 0")
		if projectile_lifetime <= 0.0:
			out.append("teleguiado precisa de projectile_lifetime > 0 (nunca persegue para sempre)")
	if projectile_count > 1 and burst_interval <= 0.0:
		out.append("rajada precisa de burst_interval > 0")
	if sprite_sheet != null and not (sprite_sheet is Texture2D):
		out.append("sprite_sheet invalido")
	return out
