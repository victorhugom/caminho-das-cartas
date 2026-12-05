> **ARQUIVADO — SUBSTITUÍDO PELO ROADMAP V2.2 (2026-12-04).** Mantido só como histórico. A numeração de marcos deste documento (M2 = Card System, M3 = identidade visual, M4 = UI/UX, M5 = Mundo do Vazio, M6 = Demo) **não vale mais**. Referência atual: [`../roadmap.md`](../roadmap.md).

# Roadmap executável — Demo 1.0: Mundo do Vazio

Criado em 2026-12-04 a partir da leitura do projeto. Estimativas **relativas** (P = pequeno, M = médio, G = grande, GG = muito grande; ~1 : 3 : 8 : 20).
Prioridade: **P0** essencial para a demo · **P1** polimento importante · **P2** adiável.

## 0. Estado real confirmado (2026-12-04)

| Item | Achado |
|---|---|
| Repositório | `O Mistério das Cartas (GIT)/aprendendoGodot`, branch `main`, `HEAD f71389d` (2026-11-28), igual a `origin/main`; `origin` = `victorhugom/caminho-das-cartas` (outro dono) |
| Consolidação anterior | **não commitada**: 24 arquivos modificados + ~120 caminhos novos (docs, tests, tools, gdUnit4, `.uid`, `CLAUDE.md`) só na árvore de trabalho. Ponto de recuperação: `refs/backup/pre-fase0` (`13e9f4b`) + 1 stash antigo do GitHub Desktop |
| Baselines visuais | 7 cenários aguardando sua aprovação ⇒ G5/G6 vermelhos de propósito |
| Branch remota `card_system` | existe (`22c5be0 Card System projectiles`); não analisada nesta sessão — verificar antes do M2 para não duplicar trabalho |
| MCP | postura documentada em `docs/ai-dev-environment/godot-mcp-local.md`; **não reverificada nesta sessão** (não foi necessário abrir o editor) — rodar `tools\mcp\verify-auth.ps1` no início do M1 |
| Skills | Superpowers **não está disponível** neste perfil do Claude Code; UI UX Pro Max está **desabilitada** no projeto (`.claude/settings.local.json`) e seu marketplace não aparece instalado neste perfil. O planejamento foi feito manualmente seguindo o mesmo método (brainstorm → spec → plano → TDD). Nada instalado |
| Prancha v003 / v003r1 | **não anexada e inexistente no disco**. Existe `concept/1.png` (prancha conceitual anterior dos 5 mundos) |

## 1. Diagnóstico das mecânicas (resumo; detalhes nos documentos dos marcos)

* **Combate**: mira em 4 direções pela última direção de movimento; o movimento trava durante a animação de ataque; o tiro sai no keyframe
  (0,3–0,4 s de latência); a origem vem de 4 marcadores fixos; os projéteis não verificam paredes ao nascer; `Shooter` é compartilhado com o `EnemyEye`.
  O elemento do projétil **não altera o dano**. Detalhes: [m1-combat-2.0/plan.md](../m1-combat-2.0/plan.md).
* **Cartas**: definições já estão separadas do estado (`CardConfig`/`CardData*`). Cada carta é um "pente" de N usos. A mão tem 3 slots com
  compra aleatória (`Q`, que custa 1 de vida). O ataque básico infinito já existe como carta-base. O baralho é restaurado inteiro a cada troca de
  sala, então não há escassez. O loot nunca é recusado. Há dois saves sem versão. Detalhes: [m2-card-system-2.0/spec.md](m2-card-system-spec-v2.1.md).
* **Mundo**: o fluxo completo existe do lobby até o chefe. Faltam ritmo (106 inimigos), tutorial, fases do chefe, barra do chefe, reset na
  derrota, tela de conclusão e configurações. Detalhes: [m5-void-world/content-audit.md](../m6-level-design-narrative/content-audit.md).

## 2. Dependências entre marcos

```mermaid
flowchart LR
  M0[M0 Base consolidada<br/>commits + baselines] --> M1[M1 Combat 2.0]
  M1 --> M2[M2 Card System 2.0]
  M2 --> M4[M4 UI/UX 2.0<br/>inventário, mão, HUD]
  M3a[M3a Guia visual 5 mundos<br/>+ amostra Vazio] --> M3b[M3b Reformulação<br/>assets do Vazio]
  M3a --> M4
  M1 --> M5[M5 Mundo do Vazio<br/>jornada, chefe, narrativa]
  M2 --> M5
  M3b --> M6[M6 Demo 1.0<br/>polimento, playtests, build]
  M4 --> M6
  M5 --> M6
```

* M3a (paleta e guia) **não depende** de código: pode correr em paralelo com M1/M2, assim que você entregar as referências (D-20).
* M4 depende das regras do M2 (o inventário só pode ser desenhado depois que as regras existem) e dos tokens do M3a.
* O redesenho de nível do M5 (ritmo, posicionamento) depende do M1 (a mira 360 muda a dificuldade dos inimigos) e do M2 (frequência de loot).
* Narrativa do M5 (texto, cenas) depende só das suas respostas (D-30) e pode ser escrita a qualquer momento.

## 3. Backlog por prioridade

| ID | Tarefa | Marco | Prior. | Tam. |
|---|---|---|---|---|
| B-00 | Executar commits locais 1–5 da consolidação + aprovar baselines (sem push) | M0 | **P0** | P |
| B-01 | Testes de caracterização: Shooter/EnemyEye, consumo de uso, carta básica | M1 | **P0** | P |
| B-02 | Driver de cenário: ops `aim` e `mouse_move` | M1 | **P0** | P |
| B-03 | API vetorial em `Projectile`/`Shooter` (string mantida) | M1 | **P0** | P |
| B-04 | Componente `CardAim` (pivô, carta orbitando, muzzle, fontes de mira) | M1 | **P0** | M |
| B-05 | Disparo no clique, sem bloqueio de movimento, corpo vira para a mira, `_unhandled_input` | M1 | **P0** | M |
| B-06 | Origem segura junto a paredes | M1 | **P0** | P |
| B-07 | Cadência explícita (derivada) + segurar para atirar; separar binds duplicados de esquiva/bloqueio | M1 | **P0** | P |
| B-08 | Feedback: recuo, flash, partículas, impacto, retícula placeholder | M1 | P1 | M |
| B-09 | `RunCardInventory` (regras puras) + testes completos | M2 | **P0** | M |
| B-10 | Mão por seleção manual (fim da compra aleatória); básico fora dos slots | M2 | **P0** | M |
| B-11 | Loot com capacidade (fica no chão quando cheio) + aviso | M2 | **P0** | P |
| B-12 | Persistência entre salas + restauração da sala na derrota; versão de save + migração | M2 | **P0** | M |
| B-13 | Upgrade de capacidade (item) | M2 | P1 | P |
| B-14 | Auditoria de assets usados × não usados (por mundo, função, compartilhamento) | M3 | **P0** | M |
| B-15 | Paletas dos 5 mundos + hierarquias (guia conciso) | M3 | **P0** | M |
| B-16 | Amostra de reformulação do Vazio (1 sala real) com antes/depois | M3 | **P0** | G |
| B-17 | Reformulação completa do Vazio (tiles, props, inimigos, chefe, projéteis, VFX) em arquivos novos | M3 | **P0** | GG |
| B-18 | Resolução-base / escala inteira / filtro de textura (D-21, D-22) | M3 | P1 | P |
| B-19 | Wireframes + alternativas + proposta visual (menu, HUD, inventário, mão, carta detalhada, preparação, loot, pausa, derrota, conclusão) | M4 | **P0** | M |
| B-20 | Design system em `Theme` do Godot + componentes reutilizáveis (painel, botão, carta, tooltip) | M4 | **P0** | G |
| B-21 | Telas: HUD de combate, inventário/mão, notificações de loot, pausa+configurações, derrota, conclusão | M4 | **P0** | G |
| B-22 | Menu inicial e preparação da partida | M4 | P1 | M |
| B-23 | Arraste e solte no inventário (clique + atalhos são P0) | M4 | P2 | M |
| B-24 | Corrigir bugs de fluxo: porta da d4, chaves acumulando, saves sem reset, recompensas interagíveis antes do chefe | M5 | **P0** | P |
| B-25 | Redesenho do ritmo do overworld (≈30–40 inimigos, 2 santuários) | M5 | **P0** | G |
| B-26 | Tutorial integrado ao nível | M5 | **P0** | M |
| B-27 | Chefe: 2 fases, barra de vida, telegrafia, cadência corrigida | M5 | **P0** | G |
| B-28 | Introdução e conclusão narrativas (após D-30) + tela de conclusão | M5 | **P0** | M |
| B-29 | Dano elemental (fraquezas) | M5 | P2 | M |
| B-30 | Música de chefe, mixagem, volume nas configurações | M5/M6 | P1 | M |
| B-31 | Revisão de textos (ortografia dos diálogos) | M5 | P1 | P |
| B-32 | Mira por joystick direito (mobile/gamepad) | — | P2 | M |
| B-33 | Plano e rodadas de playtest externo (≥5 pessoas novas) | M6 | **P0** | M |
| B-34 | Build Windows: preset, `check_export -Boot`, teste em máquina limpa, desempenho | M6 | **P0** | M |
| B-35 | Balanceamento final (cartas, loot, inimigos, chefe) a partir dos dados de playtest | M6 | **P0** | M |
| B-36 | Limpeza de conteúdo não usado da build (pacotes externos, cenas de teste, `.tmp`) | M6 | P1 | P |

Soma aproximada: P0 ≈ 140 unidades relativas; o M3 (arte) é o maior bloco e o maior risco de prazo.

## 4. Riscos

| # | Risco | Tipo | Mitigação |
|---|---|---|---|
| R-T1 | Produzir em cima de mudanças não commitadas (sem ponto de recuperação por marco) | técnico | B-00 antes de tudo |
| R-T2 | Movimento de mouse injetado pode não atualizar `get_global_mouse_position()` nos cenários | técnico | `aim_override` + teste gdUnit da conversão; documentar como limitação |
| R-T3 | Remover o bloqueio de movimento muda a dificuldade de todos os encontros | design | medir no playtest do M1; ajustes no M5 |
| R-T4 | Migração 4.7 de mão única, remoto de outro dono | processo | combinar com o dono antes de qualquer push (fora do escopo desta etapa) |
| R-T5 | Branch remota `card_system` com trabalho paralelo | processo | comparar antes do M2 |
| R-T6 | `main.tscn` grande (~720 KB) editado só via MCP; risco de conflito | técnico | editar em sessões curtas; commits pequenos por área |
| R-C1 | Prancha v003 ausente; o conceito existente (Vazio carmim/roxo) diverge da direção do documento (índigo/azul/dourado) | criativo | D-20: entregar as referências; amostra antes de expandir |
| R-C2 | Reformular sprites por paleta sem perder leitura (inimigos × fundo) | criativo | regra de contraste por função; teste em escala de cinza; amostra numa sala real |
| R-C3 | Narrativa do chefe/guardião não está documentada (só implícita) | criativo | perguntas da auditoria; nada é inventado |
| R-C4 | Escopo de arte (GG) concorre com o polimento | prazo | cortar o Vazio para 2 santuários; arte reformulada só no que aparece na demo |
| R-C5 | Pausar o inventário elimina a tensão da escassez | design | testar pausa × câmera lenta (D-11) |

## 5. Critérios de aceite

* **M0** — commits locais 1–5 feitos e revisados por você; baselines aprovados; `gate.ps1` verde na base; tag local `demo-base`.
* **M1** — ver os 10 critérios em [m1-combat-2.0/plan.md §4](../m1-combat-2.0/plan.md).
* **M2** — todas as regras da spec §4 cobertas por testes gdUnit (lista da §6) com 0 falhas; invariante de não duplicação verificada em todas as
  operações; saves antigos reais carregam e migram sem perda; cenários de loot cheio, troca de sala e derrota passam; o fluxo jogável sem compra
  aleatória funciona com as entradas atuais, ainda antes da UI final.
* **M3** — guia com paleta-base, hierarquia e cores por função dos 5 mundos aprovado; amostra do Vazio com antes/depois em cena real **aprovada
  por você**; depois disso, todos os assets do Vazio usados na demo reformulados **em arquivos novos** (originais intactos), mesma resolução,
  transparência e grade de spritesheet (verificação automática de dimensões/alfa) e o amarelo do Maguinho preservado; leitura de gameplay
  validada (inimigos e projéteis distinguíveis do fundo em captura em escala de cinza).
* **M4** — wireframes e proposta visual aprovados; `Theme` único aplicado a todas as telas prioritárias; inventário mostra capacidade
  (usada/máx.), duplicatas, mão, efeitos e restrições; todos os fluxos jogáveis só com teclado+mouse; legível a 1280×720 e a 1920×1080;
  cenários de fluxo (abrir inventário, mover carta, fechar, usar) passando.
* **M5** — jornada de 8 etapas jogável do início ao fim, sem erros no log; tempo da primeira partida entre 20 e 30 min (medido com
  ≥3 jogadores); chefe com fases e barra de vida; conclusão narrativa aprovada por você; bugs B-24 corrigidos com testes.
* **M6** — ≥2 rodadas de playtest externo (≥5 pessoas novas no total) registradas e com os ajustes aplicados; build Windows testada numa
  máquina sem o Godot instalado; 60 FPS estáveis na máquina-alvo mínima (a definir); derrota e reinício sem perda indevida; nenhum bloqueador
  aberto.

## 6. Organização das branches (tudo local; push só com sua autorização)

```
main (f71389d, = origin/main)          ← não recebe trabalho direto
 └─ chore/godot-4.7-migration          ← commits 1–5 da consolidação (M0)   → tag local demo-base
     └─ production/demo-1.0            ← integração da demo (merge --no-ff de cada marco aceito)
         ├─ demo/m1-combat-aim
         ├─ demo/m2-card-system
         ├─ demo/m3-void-art           (assets novos; originais intocados)
         ├─ demo/m4-ui-design-system
         ├─ demo/m5-void-world
         └─ demo/m6-polish
```

* Uma branch por marco, saindo de `production/demo-1.0` atualizada; commits pequenos (um por etapa do plano), mensagens em inglês no padrão
  já proposto (`feat:`, `fix:`, `test:`, `docs:`, `art:`).
* Ao aceitar um marco: merge `--no-ff` em `production/demo-1.0` + tag local `demo-mN-accepted` (ponto de recuperação).
* Assets: decidir sobre Git LFS **antes** do M3 (baselines e arte nova somam dezenas de MB).
* `refs/backup/pre-fase0` permanece intocado.
