# OMDC — Xamã V02.2 | Adendo ao Handoff Mestre V2.2

**Status:** direção artística aprovada por Mateos em 09/12/2026; versão de produção V02.2 aplica a última correção de profundidade. Substitui V01, V02 e V02.1 exclusivamente para o Xamã. Não alterar os demais inimigos nem o Handoff Mestre original.

## Regra visual obrigatória
- DOWN: orbe à frente do corpo, no lado já aprovado; UP: orbe no lado oposto da tela e atrás do corpo e dos tentáculos. O corpo deve ocultar os pixels sobrepostos do orbe. Não espelhar o sprite inteiro nem mudar a paleta.
- A conjuração UP mantém o orbe atrás durante a antecipação e deixa a energia aparecer acima do corpo na liberação. Os outros estados e direções não mudam. O efeito é incorporado ao atlas PNG, portanto não adicionar outro orbe em runtime.
- As últimas imagens geradas são referências visuais, não assets nativos. Importar exclusivamente os PNGs RGBA em `sprites/`. Não importar GIF, WebP, pranchas ou fontes como texturas de produção.

## Integração Godot
1. Abrir e auditar a branch de trabalho efetiva; preservar alterações existentes. Ler o Handoff Mestre V2.2 antes de implementar.
2. Extrair o ZIP `OMDC_Xama_Sprites_V02_2.zip`. Copiar `sprites/` e `xama_sprite_frames.tres` para `res://assets/enemies/xama/`. Usar filtro Nearest. 64 × 64 por célula, RGBA, sem espaçamento. Origem proposta (32,57), offset (0,-25) com sprite centralizado. Sombra já incorporada.
3. Configurar AnimatedSprite2D com `idle_down/right/up/left`, `walk_*`, `attack_*`, `hit_*`, `death`. Linhas 0 DOWN, 1 RIGHT, 2 UP, 3 LEFT. Morte compartilhada.

| Estado | Quadros por direção | FPS | Loop |
|---|---:|---:|---|
| idle | 6 | 8 | sim |
| walk | 6 | 10 | sim |
| attack | 10 | 12 | não |
| hit | 4 | 12 | não |
| death | 19 (única) | 12 | não |

4. Evento de liberação sugerido: índice 5 (sexto quadro), uma única vez por ataque. O orbe é visual; não confundir com projétil ou hitbox. Comportamento de suporte, buff, alcance, dano, cooldown e posicionamento nas dungeons precisam de aprovação de game design; não assumir valores. Não remover outros inimigos por causa desta entrega. Remover o Xamã somente após finalização da morte.
5. Validar importação, compilação do TRES, transições nas quatro direções, profundidade UP em todos os estados, contraste nas seis regiões, ausência de orbe duplicado, alinhamento da sombra, integridade dos outros inimigos e regressões. Registrar capturas e resultados. Não fazer push sem autorização.

## Rastreabilidade e QA
- Fontes: Eye `assets/enemies/enemy1-Sheet.png` (blob 3c036928e63285f82d2e15fcc7cd5a803aad24eb), TriEye `assets/enemies/melee-Sheet.png` (blob af59e775a390047e6839c61b2b4b8a5f8dd632c3), branch main. Cópias Coral aprovadas em `fontes/`.
- 123 frames, 17 animações; 26 frames UP alterados, 97 frames restantes pixel a pixel idênticos à V02.1. Recurso TRES idêntico. Comparação `comparacao_up.png` e previews por estado.
- `gerar_repouso_up.py` e `gerar.py` permitem regenerar (Pillow, NumPy, SciPy). Nenhum arquivo do repositório alterado; runtime Godot não testado nesta sessão. O ajuste nativo reproduz a direção visual aprovada, mas a nova renderização ainda não foi aprovada separadamente pelo usuário.
