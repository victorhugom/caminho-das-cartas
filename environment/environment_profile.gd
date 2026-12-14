class_name EnvironmentProfile
extends Resource
## Perfil ambiental (Sprint 08): TODOS os numeros visuais de uma regiao num unico Resource. Nova regiao = duplicar um
## `.tres` de `environment/profiles/` e mudar valores (docs/environment-profiles.md); nenhum shader/script e duplicado.
## Os perfis 01..06 seguem `assets/environment/atmosphere/presets_v01.json` (paletas aprovadas); a distribuicao entre
## mapas e decidida no level design (Sprint 09) em `EnvironmentRegistry`, nunca dentro do mapa.

@export var id: StringName = &""
@export var display_name := ""
@export_multiline var note := ""

@export_group("Mundo")
## true = o perfil dita o CanvasModulate do mapa (senao fica o ambiente atual do mapa/VoidChromatic)
@export var override_ambient := false
@export var ambient_color := Color(0.72, 0.78, 0.96)

## pasta com Tilesets.png / vegetation.png / propsandbuildings.png recoloridos da regiao
## (assets/world/regions/NN/); vazio = o visual atual do mapa (M2, VoidChromatic)
@export_dir var atlas_dir := ""

@export_group("Ceu cosmico")
## false (dungeon) = sem ceu e sem nevoa externa; so luz local e particulas
@export var outdoor := true
@export var sky_space := Color(0.035, 0.043, 0.098)
@export var sky_nebula := Color(0.176, 0.141, 0.337)
@export var sky_nebula_high := Color(0.263, 0.271, 0.533)

@export_group("Nevoa")
@export var fog_enabled := true
@export_range(0.0, 1.0) var fog_strength := 0.7
@export_range(0.0, 1.0) var fog_density := 0.66
@export var fog_dark := Color(0.043, 0.055, 0.122)
@export var fog_light := Color(0.09, 0.114, 0.216)
## raio sem nevoa ao redor do jogador e onde a nevoa chega ao maximo (px de mundo)
@export_range(16.0, 600.0) var fog_clear_radius := 150.0
@export_range(32.0, 900.0) var fog_outer_radius := 340.0

@export_group("Luz")
@export var light_color := Color("#78c9c5")
@export_range(0.0, 1.5) var light_energy := 0.38
@export_range(1.0, 8.0) var light_scale := 3.0

@export_group("Corrupcao")
## 0 = intocado, 1 = totalmente corrompido: densidade da decoracao corrompida e quantidade de particulas "doentes"
@export_range(0.0, 1.0) var corruption := 0.0
## pasta de sprites de assets/environment/corruption/<regiao>/ ("01".."06")
@export var corruption_region := "01"
## tipos de decoracao permitidos (ver CorruptionDecor.KINDS)
@export var props: Array[StringName] = [&"fissure", &"roots", &"nodules"]
## decoracoes por 100x100 px caminhaveis com corrupcao = 1 (multiplicada por `corruption`)
@export_range(0.0, 4.0) var decor_density := 0.8
## Decoracao NATURAL (tipos com `natural` em CorruptionDecor.KINDS: roots, plant, tree), por 100x100 px e
## INDEPENDENTE de `corruption` (V0.4: corrupcao 0 nao pode ser regiao sem vegetacao). Com valor >= 0 os naturais usam
## so este numero e os corrompidos continuam em `decor_density * corruption`. -1 = comportamento legado (tudo escala com
## a corrupcao); as regioes 02-06 seguem assim para o desenho aprovado nao mudar.
@export_range(-1.0, 4.0) var natural_density := -1.0

@export_group("Bordas")
## Acabamento das bordas das ilhas (so visual, sem colisao): fragmentos de ruina FORA da borda e, para os tipos de
## corrupcao listados, na faixa interna da borda. 0 = desligado (legado). Unidade: pecas por 100 px de borda.
@export_range(0.0, 6.0) var rim_density := 0.0
## pasta de props de dungeon usada nos fragmentos: "castelinho", "alcapao" ou "fortaleza" (assets/dungeons/<x>/props/)
@export var rim_style := ""
## tipos de CorruptionDecor.KINDS: `rim_*` (arquitetura, fora da borda) e/ou corrupcao/vegetacao (faixa interna)
@export var rim_props: Array[StringName] = []

@export_group("Particulas")
@export_range(0, 60) var particle_count := 18
@export var particle_color := Color(0.62, 0.86, 0.9, 0.55)
@export var particle_speed_min := 3.0
@export var particle_speed_max := 9.0


## Escreve em `out` a mistura a->b (t 0..1). Campos discretos (listas, regiao, flags) vem de `b` a partir de t >= 0.5.
static func blend_into(out: EnvironmentProfile, a: EnvironmentProfile, b: EnvironmentProfile, t: float) -> void:
	var source := b if t >= 0.5 else a
	out.id = source.id
	out.display_name = source.display_name
	out.override_ambient = b.override_ambient
	out.outdoor = source.outdoor
	out.atlas_dir = source.atlas_dir
	out.fog_enabled = b.fog_enabled
	out.corruption_region = source.corruption_region
	out.props = source.props
	out.rim_density = source.rim_density  # bordas: discretas (refazem a decoracao, nao se interpolam)
	out.rim_style = source.rim_style
	out.rim_props = source.rim_props
	out.ambient_color = a.ambient_color.lerp(b.ambient_color, t)
	out.sky_space = a.sky_space.lerp(b.sky_space, t)
	out.sky_nebula = a.sky_nebula.lerp(b.sky_nebula, t)
	out.sky_nebula_high = a.sky_nebula_high.lerp(b.sky_nebula_high, t)
	out.fog_strength = lerpf(a.fog_strength, b.fog_strength, t)
	out.fog_density = lerpf(a.fog_density, b.fog_density, t)
	out.fog_dark = a.fog_dark.lerp(b.fog_dark, t)
	out.fog_light = a.fog_light.lerp(b.fog_light, t)
	out.fog_clear_radius = lerpf(a.fog_clear_radius, b.fog_clear_radius, t)
	out.fog_outer_radius = lerpf(a.fog_outer_radius, b.fog_outer_radius, t)
	out.light_color = a.light_color.lerp(b.light_color, t)
	out.light_energy = lerpf(a.light_energy, b.light_energy, t)
	out.light_scale = lerpf(a.light_scale, b.light_scale, t)
	out.corruption = lerpf(a.corruption, b.corruption, t)
	out.decor_density = lerpf(a.decor_density, b.decor_density, t)
	if a.natural_density < 0.0 or b.natural_density < 0.0:
		out.natural_density = source.natural_density  # legado nao se interpola
	else:
		out.natural_density = lerpf(a.natural_density, b.natural_density, t)
	out.particle_count = roundi(lerpf(a.particle_count, b.particle_count, t))
	out.particle_color = a.particle_color.lerp(b.particle_color, t)
	out.particle_speed_min = lerpf(a.particle_speed_min, b.particle_speed_min, t)
	out.particle_speed_max = lerpf(a.particle_speed_max, b.particle_speed_max, t)


## Problemas de configuracao (lista vazia = valido). Usado pelos testes e pela fabrica dos perfis.
func problems() -> Array[String]:
	var out: Array[String] = []
	if id == &"":
		out.append("id vazio")
	if fog_outer_radius <= fog_clear_radius:
		out.append("fog_outer_radius deve ser maior que fog_clear_radius")
	if (
		corruption > 0.0
		and not DirAccess.dir_exists_absolute("res://assets/environment/corruption/%s" % corruption_region)
	):
		out.append("regiao de corrupcao inexistente: %s" % corruption_region)
	if atlas_dir != "" and not FileAccess.file_exists(atlas_dir.path_join("Tilesets.png")):
		out.append("atlas_dir sem Tilesets.png: %s" % atlas_dir)
	for kind in props:
		if not CorruptionDecor.KINDS.has(kind):
			out.append("tipo de prop desconhecido: %s" % kind)
	for kind in rim_props:
		if not CorruptionDecor.KINDS.has(kind) and not CorruptionDecor.RIM_KINDS.has(kind):
			out.append("tipo de borda desconhecido: %s" % kind)
		elif CorruptionDecor.RIM_KINDS.has(kind) and not DirAccess.dir_exists_absolute(
			(CorruptionDecor.RIM_KINDS[kind]["dir"] as String) % rim_style
		):
			out.append("rim_style sem props de dungeon: '%s'" % rim_style)
	return out
