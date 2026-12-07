# Lote 1 de cartas de upgrade permanente — PLANO (IMPLEMENTADO no M4.4: ver [m4-4-upgrades-batch1.md](m4-4-upgrades-batch1.md); o texto abaixo é o plano original)

Valida a arquitetura com **3 cartas** antes do catálogo de 17 (`metaprogression.md` §5). Não inclui o M5 (Salsicha), novos valores de mana, novos disparos ou skills. Pressupõe o lote de aposentadoria do legado (`legacy-retirement-plan.md`) ao menos até a etapa 1 (fonte nova da vida máxima).

## 1. As três cartas
| Carta | Efeito (aditivo sobre a base, nunca multiplicativo) | Unidade | Ao consumir |
|---|---|---|---|
| **Vitalidade** | +1 coração máximo | **+3 PV** (1 coração = 3 PV; base 9 PV = 3 corações) | enche o coração novo (+3 PV atuais) |
| **Expansão Arcana** | +10 MP máximos | +1 esfera futura (10 MP por esfera) | enche a esfera nova (+10 MP atuais) |
| **Agilidade** (experimental) | +velocidade de caminhada | proposta inicial **+5 %** da base (160 → 168 px/s); a esquiva (dash) NÃO muda | — |
Cada uma é uma carta **única** (`upg_vitality_1`, `upg_arcane_1`, `upg_agility_1`): níveis seguintes são cartas novas do catálogo completo. Agilidade fica marcada experimental: valor ajustado pelo simulador (`tools/balance`) e confirmado em playtest; a TriEye persegue a 128 px/s, então a razão de fuga sobe de 1,25 para 1,31.
Conflito a resolver (**O-13**): `metaprogression.md` simulou a mana base em 30 MP; o jogo hoje tem **100 MP** (`AbilityTuning.MAX_MANA`). O lote usa +10 MP sobre o valor vigente; qualquer mudança da base é decisão de balanceamento separada.

## 2. Ciclo de vida da carta (os 9 passos do pedido)
1 **Encontrar** → `CardReward` grava em `profile.found` (+ aparece na coleção como "a ativar") **na hora**. 2 **Desbloqueio permanente**: entra no catálogo de coleção como carta de uso único (marcador NOVA, igual às outras). 3 **Guardar**: fica em `found` entre jornadas; pode ou não ir ao deck da jornada (conta nos 12). 4 **Usar uma vez**: pelo sistema de cartas existente (carta na mão, tecla do slot, como uma instantânea de `AbilityDef.Kind.UNLOCK`, que já existe e hoje está reservada). 5 **Animação especial** (ver §4). 6–8 **Aplicar, consumir e salvar:** `profile.consume(card)` (move de `found` para `consumed`, **grava antes de a animação terminar**, idempotente) + entrada em `profile.achievements` (§3). 9 **Atualizar na hora** atributos e HUD (§5). Carta consumida: sai do deck (`RunCardState.remove_unit`, já existe), some da mão e **não pode ser equipada de novo** (o catálogo de coleção a exclui; `journey_is_valid` a recusa).
Uso **durante a run**: recomendado permitir (como pede o pedido), com salvaguardas: confirmação (segurar a tecla ~0,6 s ou segundo toque; evita consumo acidental de algo permanente), indisponível durante esquiva/morte, e animação com o jogador invulnerável e o relógio lento (como o ritual, 20 %). Na tela de preparação também funciona (mesma função). Nada restringe à preparação.

## 3. Modelo de dados (perfil v1 → v2 aditivo)
- `found` / `consumed` já existem; níveis e bônus são **derivados** de `consumed` por um catálogo (`UpgradeCatalog`: id, família, stat, quantidade, unidade) — sem contador separado que possa divergir.
- **Registro permanente de conquistas:** `achievements: [{id, kind, spot, run}]`, só acrescenta (nunca remove nem reordena), `run` = número da run (sem data/hora, só local). Sobrevive a reset de progresso? O reset arquiva o arquivo (já existe), não apaga.
- Migração: campos opcionais, perfis atuais carregam sem perder nada (padrão do `examined`).
- Telemetria: `meta_tier` (soma de níveis), upgrades consumidos na run.

## 4. Arquitetura compatível com a Salsicha (M5)
Uma só família: `AbilityDef.Kind.UNLOCK` + `SingleUseEffect` (subclasse de `AbilityEffect`: `card_id`, `apply(profile, run)`, `describe()`). Upgrades de atributo e a Salsicha (`unlock_monster`) diferem **só no efeito** e na animação (a do Monstro, própria, é M5). Ponto de coleta único (`RESERVED_UNLOCKS` hoje; passa a ser `SingleUseCatalog`). Já existem: `find_single_use`, `consume`, `RunCardState.remove_unit`, `RunState.add_upgrade("max_health")`. Falta: efeito aplicado a partir do perfil na criação da run (`RunState.apply_profile_stats`), mana máxima e velocidade no `Player`, sinais de HUD.

## 5. Atributos e HUD ao vivo
- **Vida:** `RunState.add_upgrade(max_health)` já ajusta; `HealthBar` reconstrói corações (`ceil(max/3)`) — falta sinal `max_changed` para animar o coração novo.
- **Mana:** `ManaPool.maximum += 10` (e `current += 10`); HUD atual (barra) já lê `maximum`. **Preservado no planejamento:** economia de mana baseada em abates (`MANA_PER_COMMON_KILL = 5`, regen 8/s) intacta; HUD de **esferas azuis, 10 MP por esfera, preenchimento radial do centro para fora**, fase 4.10 (`metaprogression.md` §8) — o upgrade "materializa" uma esfera nova.
- **Velocidade:** `Player.walk_speed` somado do perfil na criação do jogador; esquiva e inimigos intocados.

## 6. Recursos artísticos (auditoria do que existe)
Existem e servem: fundos de carta (`assets/cards/{neutral,especial,…}/*cardbg.png`, faces), **`neutral/hpicon.png`** (Vitalidade), `especial/transformationicon.png` (Salsicha), `gui/heart.png`, `gui/staminabar*.png` (mana atual), partículas/sons do ritual (animação provisória).
**Ilustrações novas necessárias para o lote 1** (só com sua aprovação; provisório até o M8):
| # | Arte | Uso | Prioridade | Provisório |
|---|---|---|---|---|
| 1 | Ícone **Expansão Arcana** (esfera azul com brilho) | carta + tooltip | P1 | `neutralshooticon` + texto |
| 2 | Ícone **Agilidade** (bota/asa) | carta + tooltip | P1 | idem |
| 3 | Moldura/estado **"a ativar"** das cartas de uso único | distingue de cartas repetíveis | P2 | fundo `especial` |
| 4 | **Esfera de mana** (contorno + preenchimento radial, ~16×16) | HUD (fase 4.10, não neste lote) | P0 da 4.10 | barra atual |
| 5 | Animação de ativação (flash/anel dourado em pixel art) | passo 5 | P2 | partículas do ritual |
Vitalidade não precisa de arte nova.

## 7. Fases e testes (cada uma com gate, sem balanceamento misturado)
- **4.4a dados** (sem efeito de jogo): `UpgradeCatalog`, `achievements`, `SingleUseEffect`, migração; testes: consumo idempotente, consumida não equipa/não concede de novo, registro só cresce, perfil antigo carrega.
- **4.4b efeitos e HUD:** vida/mana/velocidade lidas do perfil na run; sinais de HUD; testes + `health_save_*`, `ability_mana_cooldown` sem divergência com 0 upgrades.
- **4.4c ativação:** tecla da mão + confirmação + animação + salvamento; cenário novo (estado exato) e baseline sua.
- **4.4d colocação e playtest:** os 3 pontos únicos (proposta de lugares só depois da sua aprovação; a distribuição atual não foi tocada) e playtest instrumentado com a coleção real.
Decisões abertas: **O-13** (mana base), **O-14** (valor de Agilidade e se o dash acompanha), **O-15** (confirmação por segurar vs. segundo toque), **O-16** (onde colocar as 3 cartas), arte nova (§6).
