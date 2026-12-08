# V22 — Fogo V04 (meteoro): planejamento técnico (histórico; implementado no Sprint 02 — ver [fire-meteor.md](fire-meteor.md). Mudança decidida pelo diretor: **as paredes PROTEGEM** os inimigos, ao contrário do que esta proposta dizia)

Data: 2026-12-08 · Estado: **proposta para aprovação**. Nenhum código, arte ou teste do meteoro foi escrito. Fonte da arte: `fogo_v04.zip` (Handoff Mestre V22 §4: "Fogo: meteoro cai sobre o alvo; área; não projétil de trajetória reta").

## 1. Assets aprovados (fogo_v04)

| Arquivo | Quadros | Conteúdo | Uso proposto |
|---|---|---|---|
| `conjuracao.png` | 8 × 32×32, 12 FPS, sem loop | faísca que cresce e se dissipa | na carta orbital, só os 4 primeiros quadros (0,33 s) |
| `percurso.png` | 8 × 32×32, 12 FPS, loop | bola de fogo com cauda, **cabeça para a direita (+X)** | o meteoro em queda: girado +90° (cabeça para baixo, cauda para cima) |
| `impacto.png` | 8 × 32×32, 12 FPS, sem loop | explosão que cresce e vira fagulhas | no ponto de impacto, no chão |

Manifesto: pivô (16,16), filtro nearest, "ancorar a colisão no núcleo luminoso; não usar a cauda como hitbox; sem validação no Godot". Prévia: `img/fogo_v04_sheets.png` (linhas: conjuração, percurso, impacto).

Achados que afetam o desenho:
- **Não há asset de antecipação** (sombra/marcador de alvo). Proposta: marcador procedural (círculo + anel tracejado), a mesma linguagem do `CardAim` em modo de preparação — não é arte nova.
- A arte é de **bola de fogo horizontal**; o meteoro vertical exige girar o `percurso` 90°. Funciona sem regenerar arte (a cauda aponta para cima).
- O quadro de impacto tem 32 px de lado (~16 px de raio visível) e a área de dano existente é 32 px de raio. Para a explosão cobrir a área real: ampliar **só o impacto em 2× inteiro** (nearest, 64 px) — decisão de arte a confirmar; alternativa: manter 1× e reduzir o raio de dano para 16 px.

## 2. Arquitetura atual (o que se reaproveita)

- `AbilityDef.Delivery` (PROJECTILE, GROUND_SPIKES) → acrescentar `METEOR`; a tabela `AbilityTuning._DELIVERY` escolhe a entrega por carta (já é assim para a Terra).
- `Player._cast` roteia por entrega, depois de `mana.can_spend`, recarga e `card_aim.solve_shot()`; o gasto de mana/recarga/telemetria é um só para todas as entregas.
- **Modo mirado já existe**: `AbilityDef.Kind.TARGETED` (tecla abre preparação com pré-visualização; clique confirma), `CardAim.show_preview(range, radius)` e `target_point()` (ponto ao longo da mira, na distância do cursor limitada ao alcance). Nenhuma carta usa TARGETED hoje; a Vidinha é INSTANT.
- Dano em área reutilizável: o padrão de `EarthSpikes._hurt_around` (consulta de círculo na máscara de hurt boxes + `HurtBox.take_hit`, uma vez por alvo). Proposta: extrair para um auxiliar compartilhado (`AreaHit`) quando o meteoro for implementado, com os testes da Terra intactos.
- Plano do chão (Sprint 01B): linha de pés do conjurador; ponto de impacto e marcador ficam no plano do chão, y-sort pela base.

## 3. Decisão de interação (recomendação)

**Manter Fogo como carta de tiro (`Kind.SHOT`, entrega `METEOR`)**: a tecla seleciona, o botão esquerdo dispara — o esquema aprovado no M3 não muda. Enquanto Fogo estiver selecionada, o marcador de alvo fica visível no ponto do cursor (reuso de `show_preview`); o clique lança o meteoro naquele ponto. A alternativa (`Kind.TARGETED`: tecla abre preparação, clique confirma) dá um passo a mais por uso e muda o ritmo de combate; não recomendada, mas é compatível com o código existente.

## 4. Comportamento proposto

1. **Seleção do ponto:** `CardAim.target_point()` — o cursor, limitado a `[48, 192]` px a partir da carta, no plano do chão (usa a linha de pés como os espigões). Sem cursor (toque/gamepad): 128 px ao longo da mira.
2. **Antecipação:** o marcador (círculo de 32 px de raio) aparece **na seleção** e fica **travado no ponto** a partir do clique até o impacto; vermelho se o ponto for inválido.
3. **Sequência:** clique → conjuração na carta (0,33 s, 4 quadros) com o marcador travado → o meteoro nasce 160 px acima do ponto e cai em 0,25 s (cerca de 640 px/s) → impacto no chão. **Impacto 0,58 s após o clique.**
4. **Dano:** no primeiro quadro do impacto, círculo de 32 px de raio no ponto; todo hurt box dentro leva o dano **uma vez**; inimigos que saírem da área durante os 0,58 s escapam (é a habilidade do jogador).
5. **Obstáculos:** o meteoro é aéreo — **paredes não o bloqueiam nem protegem alvos** dentro da área. O ponto é **inválido** (marcador vermelho, lançamento recusado sem gastar mana nem iniciar recarga, como um tiro bloqueado) se cair dentro de um colisor de parede/móvel; ponto acima de vazio é válido.
6. **Alcance:** cursor mais longe que 192 px é puxado para 192 px; mais perto que 48 px é empurrado para 48 px (evita acertar o próprio jogador na hora).
7. **Profundidade:** meteoro e impacto são nós próprios sob a cena, ordenados pela base no chão (mesma solução dos espigões); o corpo em queda desenha acima de tudo (z alto) até tocar o chão.

## 5. Parâmetros iniciais para aprovação

| Parâmetro | Proposta | Observação |
|---|---|---|
| Dano | **2,5** (igual ao Fogo atual) | aplicado a cada inimigo na área |
| Custo | **12 MP** (igual ao atual) | cobrado no clique (não no impacto) |
| Recarga | **0,90 s** (atual 0,50 s) | **única mudança de balanceamento**: um lançamento leva 0,58 s até o impacto; com 0,50 s haveria dois meteoros no ar. Revisar no simulador |
| Usos | os atuais da carta | sem mudança |
| Alcance | 48–192 px a partir da carta | |
| Raio da área | **32 px** (= `AbilityDef.area_radius`) | |
| Antecipação | 0,58 s (conjuração 0,33 s + queda 0,25 s) | |
| Altura inicial da queda | 160 px acima do ponto | |
| Ampliação do impacto | **2×** (só o impacto) | ver §1 |
| Vários alvos | todos na área, 1 aplicação cada | sem decaimento por distância |

## 6. Compatibilidade com a futura economia de mana

- Custo, recarga e usos ficam em `AbilityTuning._TABLE` (tabela única); o meteoro não cria recurso nem gasto próprio. Se a economia mudar (reserva, regeneração, orbes, mana por abate), o meteoro só enxerga `mana.can_spend` / `mana.spend` como qualquer carta.
- O gasto acontece no clique, antes do impacto: um modelo futuro de "reembolso por abate" continua valendo porque o abate é registrado por `HurtBox`/`Health`, não pela carta.
- O simulador ganha um comportamento `meteor` (acerto por área, atraso de 0,58 s, alvos extras) sem tocar nas demais cartas, como foi feito com `spikes`.

## 7. Estratégia de testes

- **gdUnit:** ponto limitado ao alcance mínimo/máximo; ponto em parede recusado sem gastar mana; dano uma vez por alvo; limite do raio (dentro × fora, como o teste de 14 px da Terra); atraso até o impacto (com `Engine.time_scale` para não depender da máquina); nós liberados ao fim; demais cartas continuam projéteis.
- **Cenários (janela real, determinísticos 3×):** `ability_fire_meteor` (grupo à distância, cursor fixo: marcador, queda, impacto, estado), `ability_fire_meteor_range` (cursor além/aquém dos limites), `ability_fire_meteor_wall` (ponto em parede inválido; alvo atrás de parede ainda é atingido), `ability_fire_meteor_dodge` (alvo que sai da área escapa).
- **Mutações** (mesma técnica da Terra, worktree descartável): alcance, raio, dano único, ordem de eventos, liberação de nós, entrega do `Player`.
- **Arena de playtest:** estações no `-Earth` generalizadas para `-Fire` (alvo isolado, grupo denso, alvo móvel, parede).

## 8. Riscos e decisões que dependem da direção

1. Recarga de 0,90 s (única mudança numérica) e se o Fogo continua "tiro principal" ou vira habilidade de área mais lenta.
2. Ampliar o impacto 2× ou reduzir o raio de dano para 16 px.
3. Paredes não protegem (proposta) ou protegem alvos atrás delas.
4. Ponto de impacto: cursor (proposta) ou sempre à frente na mira (mais simples para toque).
5. Alvo móvel: sem previsão de movimento (proposta), a antecipação de 0,58 s é a janela de esquiva.
6. Nada disso é implementado; a Terra e as demais cartas não são afetadas.
