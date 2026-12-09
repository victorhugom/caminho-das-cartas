# Sprint 07 — Fase A: proposta visual da HUD e do inventário (para aprovação)

Mockups em `sprint-07-hud/` (1152×648 = espaço nativo do jogo; fundo = capturas reais do jogo; só assets aprovados do pacote V2.2; gerador em `sprint-07-hud/gerador/`, fora do projeto Godot, nada do jogo foi alterado).

## Skill
**UI UX Pro Max v2.15.0** (plugin local, encontrada e lida; busca executada: design system "pixel art roguelike card game tarot", UX "disabled/feedback not color only", tipografia pixel). É orientada a web: a paleta que ela sugere (vermelho/azul neon) e o padrão "Hero-Centric" **foram descartados** por conflitar com a direção do Mundo do Vazio. Aplicadas: contraste ≥ 4,5:1 e **cor nunca como único sinal** (cada estado ganha forma: ícone/número/traço), estados desabilitados claramente distintos do normal, feedback instantâneo e curto (80–450 ms) com opção de reduzir movimento, tokens semânticos em vez de cores soltas, alvos e espaçamento consistentes, foco visível. Pixel Retro (Press Start 2P/VT323) não adotada: o projeto já tem fonte própria (Minecraft.ttf).

## Diagnóstico da interface atual (capturas reais)
1. **Texto ilegível/sobreposto nas cartas**: nome 11–12 px, "tiro · seleciona" cortado, "1 MP" sobre o ícone de mão; na mão 9–11 px.
2. **Três estados indistinguíveis**: falta de mana, recarga e esgotada usam o mesmo véu escuro; só a cor muda (vermelho). Falha o critério de "não depender só de cor".
3. **Carta fora da direção aprovada**: a HUD usa a arte legada (fundo+ícone) 74×92; os mockups aprovados usam a face V03 modular 88×132 (moldura de raridade + arte 76×76), ainda **não importada**.
4. **Faixa de informação permanente e ruidosa**: "4 / 10", "Cartas 3/12", "Tiro: Vento", "Attacar/Esquiva" ocupam o rodapé o tempo todo; nenhuma ajuda uma decisão imediata (a seleção já é mostrada na carta).
5. **Rótulo "MP"** (10 MP por esfera, escala antiga) e "poder" em cartas; pickups/descrições ainda dizem "Recupera N MP".
6. **Orbes de 18 px com aparência provisória** (desenhada em código, "arte final é M8"); o ícone de mana aprovado existe.
7. **Ritual/inventário**: sem comparação de atributos (só tooltip de texto), sem alvo de soltura claro, sem estado inválido do Embaralhar (1 de vida) visível além de uma recusa; títulos pequenos e centralizados em cima do jogo.
8. **Vida**: sem indicação de vida crítica nem de cura; coração só numérico/gráfico.
9. **Pendência de dados legados**: `Card` (widget) e pickups leem `cards/configs/*.tres` (`CardConfig`: Name, MaxCardUsage, element) e mostram números/nomes antigos. Consumidores: `cards/card.gd`, `inventory/pickable_items/pickable_card.gd`, `pickup_resolver.gd` (mapa caminho→id em `AbilityTuning.LEGACY_CARD_TO_ABILITY`), 15 instâncias em `levels/main.tscn` e dungeons. **Não serão apagados**: a Fase B faz o pickup resolver o id da carta e exibir nome/arte/custo pelo `CardDefinition` (via o mesmo componente `CardView`); o `CardConfig` fica só como chave de posicionamento nas cenas.

## Direção visual principal — "Altar de tarô"
Fiel aos mockups aprovados 02/03/04: HUD sem caixas, recursos no canto superior esquerdo, **mão de 3 cartas de 88×132 na base**, atributos comunicados por **ícones do atlas aprovado**.
- **Vida** (canto sup. esq.): corações existentes. Novo: **vida crítica** (≤ 2 unidades) = pulso lento do halo + vinheta vermelha 12 % (mock 03); dano = tremor + flash branco 100 ms; cura = brilho que sobe; capacidade nova = coração entra com anel dourado.
- **Mana** logo abaixo: só as unidades desbloqueadas (3 → 10), sem cadeado nem vazio reservado, preenchimento radial, anel que expande na nova unidade (mock 02), anel vermelho ao negar (mock 03). Número "7/10" pequeno ao lado. **Escala: 18 → 24 px** usando o ícone aprovado `mana.png` (pede decisão).
- **Mão** (mock 01/04): moldura = raridade; nome no topo; **custo = orbe + inteiro** (sem "MP"); usos "xN" só em cartas de usos finitos (as 6 originais são ilimitadas: nada é mostrado); tecla 1/2/3 acima. Estados por forma: *selecionada* sobe 8 px + cantoneiras douradas; *recarga* ampulheta + segundos + arte revela de baixo para cima; *sem mana* orbe vazio + custo em caixa vermelha + tremor ao tentar; *esgotada* X + x0 + arte cinza.
- **Informação contextual**: some "Cartas x/12", "Tiro: …" e a faixa de controles. Fica só um selo "Q Inventário 8/12" no canto sup. direito e as dicas de controle aparecem nos primeiros 60 s ou ao segurar a tecla de ajuda.
- **Ritual / inventário** (mock 05): título central, baralho oculto com contagem, 3 reveladas, mão de 3 abaixo; ao passar o mouse numa revelada, **painel de comparação** com ícones (Dano, Mana, Recarga) e setas/sinais (+/−) contra a carta do espaço alvo; arrastar mostra **alvo válido tracejado dourado** e "Fogo volta à reserva"; **Embaralhar** mostra custo "− 1 vida" e, com 1 de vida, estado desabilitado com X e "precisa de 2+". Regras e custos **inalterados** (o mockup V02 dizia "mana + recarga": está superado pela decisão do usuário, Embaralhar = 1 de vida).
- **Integração**: tudo é gerado por dados de `CardDefinition`/`AbilityDef` (nome, mana, recarga, dano, raridade, arte, usos); uma carta nova aparece em HUD, ritual e coleção sem código específico.

## Design system compacto (mock 07)
Um `ui_tokens.gd` (constantes: paleta semântica, escala 4 px, durações) + um `Theme` (.tres, gerado por `ResourceSaver`) com Label/Panel/Button; fonte Minecraft 16 (corpo), 24 (título), nearest em todos os assets, escala inteira. Componentes reutilizáveis: `CardView` (já existe, reescrito sobre a face V03), `ManaOrbs` (arte aprovada), `HeartRow`, `StatRow` (ícone + valor + delta), `Tooltip`. Sem framework novo.

## Decisões que precisam de aprovação
1. **Face de carta V03 modular (88×132)** na HUD/ritual no lugar da arte legada 74×92 (importar `cartas_tiro_v03`: base, 5 molduras, 7 artes — assets já aprovados). Observação: o pacote V03 tem arte de Básico, Água, Ar (Vento), Fogo e Terra (mais Rajada/Pesado, fora de escopo), mas **não de Vidinha**: ela usaria a arte legada dentro da moldura V03 até existir arte aprovada (decisão sua).
2. **Posição da mana**: topo esquerdo (aprovado nos mockups, mostrado) **ou** colada acima da mão (como hoje). Recomendo o aprovado.
3. **Orbe 24 px com o ícone aprovado** em vez do desenhado em código a 18 px.
4. **Nome curto**: "Ataque Básico" não cabe na face (≈ 10 caracteres). Proposta: campo opcional `short_name` em `CardDefinition` (hoje seria só dado, sem mudar mecânica); usar "Básico".
5. **Remover a faixa permanente** de texto/controles do rodapé (dicas só no início/sob demanda).
6. **Cor de "melhoria" no comparador** (verde) — a paleta atual tem só azul/dourado/vermelho; sinais +/− acompanham sempre.
7. **Fonte**: manter Minecraft.ttf (já no projeto) em vez de adicionar fonte nova.

## Fora de escopo / não alterado
Balanceamento, economia de mana, custos, regras do ritual, mecânicas, assets aprovados, ElevenLabs. Backlog mantido: baselines visuais aguardando aprovação humana; smoke com template real de release.
