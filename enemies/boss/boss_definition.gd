class_name BossDefinition
extends Resource
## Todos os numeros do confronto com o Monstro corrompido (Sprint 10), como
## EnemyDefinition/CardDefinition: o balanceamento
## da Sprint 12 edita ESTE recurso (enemies/defs/boss_void_shadow.tres), nunca o codigo do chefe. Valores provisorios.
## Tempos em segundos, distancias em px, dano em PV do jogador (o chefe nao tem dano proprio fora desta tabela).

@export var id: StringName = &"boss_void_shadow"
@export var display_name := "O Monstro Corrompido"
@export_range(10, 400) var max_health := 60
@export_range(20.0, 200.0) var walk_speed := 64.0

@export_group("Fases (fracao da vida)")
## a partir daqui (vida <= fracao) comeca a fase 2 / 3
@export_range(0.05, 0.95) var phase2_at := 0.70
@export_range(0.05, 0.95) var phase3_at := 0.35
## pausa de transicao entre fases: o chefe ruge, nao ataca e nao leva dano
@export_range(0.0, 4.0) var transition_seconds := 1.4
## pausa entre ataques em cada fase (menor = mais pressao)
@export var attack_gap: Array[float] = [1.9, 1.5, 1.0]

@export_group("Investida (fase 1 e 3)")
@export_range(0.3, 3.0) var charge_windup := 1.0  # linha vermelha no chao + brilho: o tempo de reacao
@export_range(100.0, 700.0) var charge_speed := 340.0
@export_range(80.0, 700.0) var charge_distance := 280.0
@export_range(0.1, 3.0) var charge_recover := 0.7  # vulneravel e parado depois de errar
@export_range(0.0, 6.0) var charge_damage := 2.0

@export_group("Golpe fisico (fase 1 e 3)")
@export_range(0.2, 2.0) var melee_windup := 0.55
@export_range(0.0, 6.0) var melee_damage := 2.0
@export_range(24.0, 140.0) var melee_range := 70.0

@export_group("Leque de projeteis (fase 2 e 3)")
@export_range(0.3, 3.0) var fan_windup := 0.9
@export_range(1, 15) var fan_count := 5
@export_range(10.0, 160.0) var fan_spread_degrees := 56.0
@export_range(60.0, 400.0) var fan_speed := 150.0
@export_range(0.0, 6.0) var fan_damage := 1.0
@export_range(1, 6) var fan_volleys := 2
@export_range(0.2, 2.0) var fan_volley_gap := 0.7

@export_group("Tentaculos (area; fase 2 e 3)")
@export_range(0.2, 2.0) var tentacle_warning := 0.5  # tempo do aviso de chao = duracao do chao_aviso.png
## o ataque tem 13 pulsos (3 s de animacao): so cada N-esimo gera tentaculo por fase
@export var tentacle_every_nth: Array[int] = [3, 2, 1]
@export_range(0.0, 1.0) var tentacle_aim_chance := 0.45  # chance de nascer sob o jogador
@export_range(100.0, 700.0) var tentacle_radius := 330.0
@export_range(0.0, 6.0) var tentacle_damage := 2.0
@export_range(0.0, 1.0) var tentacle_warning_flash := 1.0

@export_group("Derrota")
@export_range(1.0, 8.0) var purify_seconds := 2.5  # duracao do overlay (25 quadros a 10 FPS)


## fase (1..3) para a fracao de vida atual
func phase_for(health_fraction: float) -> int:
	if health_fraction <= phase3_at:
		return 3
	if health_fraction <= phase2_at:
		return 2
	return 1


func gap_for(phase: int) -> float:
	return attack_gap[clampi(phase - 1, 0, attack_gap.size() - 1)]


func nth_for(phase: int) -> int:
	return maxi(tentacle_every_nth[clampi(phase - 1, 0, tentacle_every_nth.size() - 1)], 1)


## ataques liberados por fase (ids tratados por VoidBoss)
func attacks_for(phase: int) -> Array[StringName]:
	match phase:
		1:
			return [&"melee", &"charge"]
		2:
			return [&"fan", &"tentacles"]
	return [&"melee", &"charge", &"fan", &"tentacles"]


func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if phase2_at <= phase3_at:
		out.append("phase2_at deve ser maior que phase3_at")
	if attack_gap.size() != 3 or tentacle_every_nth.size() != 3:
		out.append("attack_gap e tentacle_every_nth precisam de 3 valores (uma por fase)")
	if tentacle_warning < 0.2:
		out.append("aviso de tentaculo curto demais para reagir")
	if charge_windup < 0.3 or fan_windup < 0.3 or melee_windup < 0.2:
		out.append("antecipacao menor que o minimo legivel")
	return out
