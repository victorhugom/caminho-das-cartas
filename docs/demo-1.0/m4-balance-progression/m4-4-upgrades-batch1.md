# M4.4 — Primeiro lote de cartas de upgrade permanente (implementado, aguarda aprovação)

Escopo: 3 cartas de uso único (Vitalidade, Expansão Arcana, Agilidade), fonte única dos atributos máximos, aposentadoria do
legado em commits separados, ativação por segurar a tecla, HUD dinâmico, ambiente de playtest controlado. **Não** inclui o
M5, as outras 14 cartas, a troca da mana base (100 → 30) nem a orbe de mana (só planejada, §7). **Nenhuma cena de produção foi alterada.**

## 1. Fonte de verdade dos atributos (item 4)
| O quê | Onde vive | Regra |
|---|---|---|
| Valores **base** | `PlayerBaseStats` (`MAX_HEALTH` 9 PV = 3 corações; `max_mana()` = `AbilityTuning.MAX_MANA`) | uma só definição; substituiu o `user_data.tres` |
| Upgrades **permanentes** | `PlayerProfile.consumed` (perfil JSON, gravação atômica) | o registro **é** a conquista; níveis e bônus são **derivados** |
| Atributos **máximos efetivos** | `PlayerStats.derive(perfil)` = base + bônus de cada carta consumida (cada uma contada **uma vez**, teto por atributo) | função pura: derivar duas vezes dá o mesmo número; nada acumula por troca de cena nem por carga de perfil |
| Estado **temporário** da run | `RunState` (`health_current`, `mana.current`, `cooldowns`, `cards`) | morte/vitória descartam; o perfil permanece |
| Velocidade | `RunState.speed_multiplier` × velocidade base **da cena** | nunca somada ao valor já multiplicado; a esquiva não é escalada |
A run **começa** com `RunState.init_stats(derive(perfil))` (vida e mana cheias no novo máximo). Em jogo, `apply_profile_stats`
move os máximos e concede **só a diferença** (3 PV; 10 MP) — repetir a chamada não concede nada (delta contra o máximo atual).
Unidades: PV (1 coração = 3 PV), MP, multiplicador de velocidade (1,05). O-13: `derive(perfil, base_vida, base_mana)` recebe as bases;
com a base futura de 30 MP a Expansão Arcana dá **40**, não 110 (teste `test_arcane_expansion_is_independent_of_the_base_mana`). A base de hoje (100) não mudou.

## 2. Aposentadoria do legado (item 4) — 3 commits, separados do gameplay
`eccff46` fonte base de PV (`PlayerBaseStats`) · `06a08a4` runtime legado removido (mão de cartas consumíveis, `DeckBuilder`, escrita do
`user_data.tres`; a **Lilia** continua guiando coleção/baralho/cartas novas — `props/lilia_guide.gd`; texto narrativo é M6) · `1ac02cd` arquivos mortos
removidos (`CardHand`, `DeckBuilder`, `DeckCard`, `SavedGame`, `default_user_data.tres`). Mantidos: `cards/card.gd`/`card.tscn` (coletáveis do mundo), `ProfileStore.LEGACY_FILES` e `backup_legacy`
(os backups do legado em `user://legacy_backup/` seguem intactos). Dependências conferidas antes de cada remoção (inclusive campos crus, como o `player.deck_cards` do `lobby.gd`).
Intenção dos testes de `user_data`/`SavedGame` preservada: a vida máxima dos cenários (`health_save_*`) vem de `PlayerBaseStats.max_health_override`.

## 3. As 3 cartas (ids estáveis, uso único, uma vez cada)
| Carta | id | Efeito | Ao usar |
|---|---|---|---|
| Vitalidade | `upg_vitality_1` | +3 PV máx. (1 coração) | cura **só** os 3 novos; respeita o teto (12) |
| Expansão Arcana | `upg_arcane_1` | +10 MP máx. | concede 10 MP; respeita o teto (50 de bônus no catálogo completo) |
| Agilidade (experimental) | `upg_agility_1` | +5 % de velocidade de **caminhada** (160 → 168) | dash (velocidade, duração, recarga) intacto |
São `AbilityDef.Kind.UNLOCK` (tipo reservado da D-89), sem custo de mana nem recarga; `ProfileCatalog.SINGLE_USE_IDS` as lista junto da Salsicha (um teste mantém as duas listas em sincronia).

## 4. Fluxo e consistência (itens 5–6)
**Descobrir:** `PickableCard.single_use_id` (export; vale também para cenas futuras via MCP) → `PickupResolver` (`UPGRADE_FOUND`, `NO_ROOM` com baralho cheio, `ALREADY_UNLOCKED`
para ponto já usado/encontrado) → `profile.find_single_use` + **gravação imediata** (falha: a carta fica no mundo, nada é registrado) → entra no baralho da jornada.
**Guardar entre runs:** carta encontrada e não usada volta no baralho da próxima jornada (`Globals.starting_build`; tem prioridade sobre o espaço).
**Equipar:** como qualquer carta, em qualquer dos 3 slots. **Ativar:** segurar a tecla do slot **0,5 s** (`UpgradeActivator`; hipótese O-15), anel de progresso no slot (HUD "SEGURE → ATIVANDO");
soltar antes cancela; abrir menu/diálogo, morrer ou preparar uma habilidade também cancela.
**Transação** (`UpgradeActivation.activate`), nesta ordem: 1 validar (conhecida, encontrada, **não** consumida) → 2 registrar no perfil (`found → consumed`) → 3 **gravar** (atômico: tmp → verificar → `.bak` → substituir) →
4 aplicar aos atributos (derivados) → 5 retirar a carta do baralho (libera o espaço) → feedback (HUD, fx, som). Falhou a gravação: o perfil volta ao que era (`found`/`consumed` restaurados), **nada** é consumido nem concedido, a carta continua no slot e a tentativa pode ser repetida.
**Fechar o jogo no meio:** o perfil é gravado **antes** de aplicar; ou o arquivo tem o consumo (a próxima run **deriva** o benefício) ou não tem (a carta segue `found`, nada foi concedido). Não há estado intermediário persistido.
**Idempotente:** segunda chamada → `ALREADY_CONSUMED`, nada muda. **Salsicha (M5):** mesma transação, entrada própria no catálogo/efeito; nenhuma transformação foi implementada.

## 5. HUD (item 8)
Corações dinâmicos (`HealthBar.update_hearts` reconstrói quando o máximo muda: 3 → 4 corações); barra de mana lê `maximum` ("40 / 110"); slot de carta de poder mostra "poder", "SEGURE", "ATIVANDO" e o preenchimento do segurar.
**Preservado para a fase 4.10:** esferas azuis de 10 MP, preenchimento parcial, expansão radial do centro, contração ao gastar, pulso ao recuperar por abate, materialização ao ganhar uma esfera nova — **não** implementado (sem redesenho do HUD).

## 6. Arte (item 10)
Vitalidade reutiliza o `hpicon` original; as outras duas usam o ícone neutro como **marcador provisório** (o texto da carta termina com "[arte provisória]" e o catálogo as marca). Briefing técnico completo:
[art-briefing-upgrade-cards.md](art-briefing-upgrade-cards.md). Nenhuma arte original foi substituída.

## 7. O-11 — orbe de mana coletável (PLANO; não implementado neste lote)
Recompensa **alternativa** aos pontos únicos já consumidos (D-106). Regras propostas: recupera **10 MP** (1 esfera futura); **não** aumenta o máximo; **ponto único por run** (chave `collected_spots` do `RunState`, como as chaves — não volta na mesma run, volta na próxima);
**sem recuperação infinita por recarga de cena** (o ponto fica marcado na run, que sobrevive às trocas de cena); **com a mana cheia não é consumida** (continua no mundo, com a mensagem "mana cheia"; evita desperdício) — alternativa: consumir sempre (mais simples, desperdiça);
**não** é a esfera do HUD. Fase: junto da **distribuição de recompensas** (depois da aprovação do O-16 e do O-13), porque depende de onde há pontos livres e do valor da mana base (10 MP é 10 % de 100 MP, 33 % de 30 MP).

## 8. Como jogar o ciclo completo (item 12)
`.\tools\playtest.ps1 -Fresh -Upgrades` → copia o projeto para `<TOOLS>\omdc-playtest`, importa e abre o jogo com o perfil isolado `playtest` (arquivos do slot arquivados com `-Fresh`, nunca apagados; o perfil real, seus `.bak` e `legacy_backup` não são tocados).
No jogo: vá do lobby ao mundo (porta) → as 3 cartas aparecem ao redor do jogador (só no build de debug) → pegue (E) → abra o baralho (Q) e equipe → **segure a tecla 1/2/3 por 0,5 s** → morra ou vença → recomece (lobby): o benefício vale, a carta não volta.
Para repetir do zero: `-Fresh` de novo. `-InPlace` roda direto da pasta do projeto (só com o cache do editor atualizado). Telemetria: `tools\telemetry_report.ps1 -Today -StartMode real_collection` (contador `upgrades`).
Validado em execução **real** (2026-12-06): o jogo abriu, o log mostra `[profile] slot='playtest' file=…\profiles\playtest\profile.json`, `-Fresh` moveu o arquivo do slot para `profiles\_archive\`, e o SHA-256 do `profile.json`, de `legacy_backup`, `inventory_data.tres` e `user_data.tres` reais ficou idêntico antes/depois.
Achado: rodar o jogo **direto** da pasta do projeto, sem o editor aberto, falha com `Identifier "PlayerStats" not declared` (cache de classes do `.godot` desatualizado: o `--import` é do editor); por isso o padrão passou a ser a cópia importada.

## 9. Testes (item 11) e gate
`tests/test_upgrades.gd` (catálogo, atributos derivados, sem acúmulo, base-independente, o segurar e o cancelar, regras de coleta), `tests/test_upgrade_activation.gd` (efeitos, ordem salvar-antes-de-aplicar, consumo único, idempotência, falha de gravação em **cada** etapa do `ProfileStore`, persistência após morte/vitória/reinício, cinco cargas de cena sem acúmulo),
`tests/test_upgrade_player.gd` (Player real: descobrir, gravar, guardar para a próxima run, equipar, cancelar, aplicar na hora, corações do HUD, dash preservado, velocidade não reaplicada, falha de gravação e nova tentativa, persistência), cenário `upgrade_activation`
(estado exato; **baseline pendente da sua aprovação visual**). Os cenários agora usam um armazenamento de perfil descartável (`user://_scenario`): nenhum cenário lê ou grava o perfil real.

## 10. Pendências técnicas
- **Aprovação visual** dos 5 baselines pendentes (`collection_panel`, `ritual_send_to_collection`, `deck_fan_screen`, `drag_real_mouse`, e o novo `upgrade_activation`): G3-infra/G5/G6 seguem vermelhos só por isso.
- **O-16** (posições, [proposta](upgrades-batch1-distribution.md)) e inserção de `PickableCard` nas cenas via MCP (desconectado).
- **O-11** (orbe), **O-13** (mana base 100 → 30), valor de Agilidade (O-14), `sim.test.mjs` com falha pré-existente nos campos do fixture do dash (`node --test tools/balance/sim.test.mjs`; não causada por este lote).
- Animação final da ativação, arte das duas cartas, esferas de mana (M8). Uso das cartas no lobby é desativado (as habilidades também são).
- Mensagens de coleta (`message()`) ainda não aparecem como texto de HUD para as cartas de poder (só a interação do mundo).
