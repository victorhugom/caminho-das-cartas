class_name EnemyDefinition
extends Resource
## Sprint 09A: UMA variante de inimigo basico como DADO (`enemies/defs/<id>.tres`), no mesmo espirito do CardDefinition.
## A IA continua sendo a dos scripts existentes (EnemyEye / EnemyTriEye): a definicao so troca numeros, arte e o
## "comportamento de ataque" entre os que o script ja sabe fazer. Variante nova = um .tres (tools/new-enemy.ps1).
## Todos os numeros fora do tier 1 sao PROVISORIOS (balanceamento definitivo e outra sprint).

enum Attack { STRAIGHT, HOMING, MELEE }

const FAMILIES: Array[StringName] = [&"eye", &"melee"]

@export var id: StringName
@export var display_name := ""
## "eye" (Olhinho, ataque a distancia) ou "melee" (Porradeirinho, corpo a corpo)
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
@export_group("Visual")
## folha de sprites ja recolorida (mesmo layout da original). null = a arte da cena base
@export var sprite_sheet: Texture2D
@export var projectile_sheet: Texture2D
@export var light_color := Color(0.999987, 0.335532, 0.269612)
## cor do clarao do projetil (so teleguiados)
@export var projectile_glow := Color(0.868705, 0.310027, 0.660086)
@export_multiline var note := ""

const SPEED_PROPERTY := &"speed"


## true se esta variante reproduz exatamente a cena original (tier 1): nada precisa ser trocado
func is_original() -> bool:
	return tier == 1 and sprite_sheet == null and attack_behavior != Attack.HOMING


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
	var melee := enemy.get_node_or_null("MeleeCollisionBox") as MeleeCollisionBox
	if melee != null and attack_behavior == Attack.MELEE:
		melee.damage_amount = damage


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
