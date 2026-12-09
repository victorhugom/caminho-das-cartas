# OMDC — Progressão de corrupção dos inimigos V01

**Status:** conceito cromático aprovado pelo diretor artístico; implementação raster V01 para avaliação, não substituir a versão em produção sem validar. Data: 2026-12-09.

## Objetivo e escopo
Três tiers do Eye, TriEye e Xamã (V02.2). A criatura permanece reconhecível: Basic = Coral aprovado; Medium = rosa-coral inflamado e núcleo quente; Advanced = vermelho-cor coral incandescente e núcleo dourado. O verde do orbe do Xamã não muda. A corrupção é visual, não implica dano de fogo. Não criar novos tiers do Monstro/chefão, Maguinho, NPCs, cartas ou projéteis sem decisão de design.

## Arquivos
- `sprites/eye/{basic,medium,advanced}/enemy1-Sheet.png`: 1280 x 1088, grade 20 x 17 de células 64 x 64.
- `sprites/trieye/{basic,medium,advanced}/melee-Sheet.png`: 768 x 1088, grade 12 x 17 de células 64 x 64.
- `sprites/xama/{basic,medium,advanced}/{idle,walk,attack,hit,death}.png`: mesmos tamanhos, células e coordenadas do Xamã V02.2. 123 frames: idle 24, walk 24, attack 40, hit 16, death 19. Direções down/right/up/left; morte sem direção. Preservar origin (32,57), timings e sobreposição do orbe UP conforme adendo V02.2.
- `emission/`: máscaras RGBA opcionais, com coordenadas correspondentes aos atlas Medium e Advanced. Usar intensidade conservadora; desabilitar caso prejudique a leitura. Máscaras não são sprites de colisão.
- `vfx/`: atlas independentes de aura, 12 frames de 64 x 64 por camada, 768 x 64. Medium discreta, Advanced mais intensa; `back` atrás do corpo e `front` à frente. Loop sugerido de 10 FPS, ancorado próximo ao centro da cabeça, ajustar escala/offset por família. Não usar aura durante a morte ou quando ocultar telegraph, orbe ou projéteis; Basic sem aura. Escala e offsets dos previews são ilustrativos.
- `fontes/`: cópias das versões Coral locais aprovadas do Eye e TriEye (derivadas dos atlas originais do GitHub) e sprites do Xamã V02.2. Não são uma extração nova da branch de trabalho atual.
- `gerar.py`, `gerar_auras.py`: código reprodutível (Python, Pillow, NumPy, SciPy). `manifest.json` registra mapeamentos, dimensões e contagem de pixels alterados. `SHA256SUMS.txt`: integridade.
- `preview_frio.png`, `preview_quente.png`, `preview.webp`, `preview_vfx.png`, `preview_vfx.webp`: estudos, não capturas da engine.

## Integração para Claude Code
1. Auditar a branch ativa e comparar as texturas com as fontes. Não sobrescrever assets existentes nem descartar trabalho não relacionado. Criar novas texturas por tier e manter o Basic como referência. Se a branch tiver frames novos, parar e reaplicar o método aos atlas novos, validando os índices.
2. Reutilizar as definições SpriteFrames/AtlasTexture atuais, alterando apenas a textura por tier. Preservar regiões, FPS, loop, offset, pivô, escala, hitboxes e sinais. Para o Xamã, reutilizar a definição V02.2 do pacote oficial; não inventar nomes de animação.
3. Texturas em nearest, sem mipmaps para pixel art; preservar tamanho e alfa. Aura opcional em AnimatedSprite2D separado, atrás/frente; sem colisão, sem modificar a lógica de dano. Desligar em morte e testar ordenação Y-sort e a sobreposição do orbe na visão UP.
4. Separar configuração de aparência da configuração de comportamento. Eye: Basic tiro direto; Medium teleguiado; Advanced rajada teleguiada. HP 3 e 5 foram exemplos do usuário, não tabela definitiva; não fixar valores do Advanced nem transferir essa lógica automaticamente a TriEye/Xamã. Usar as decisões de gameplay vigentes, não criar novas mecânicas sem validação.
5. Validar cada direção e estado (idle/walk/attack/hit/death), comparando com os originais. Verificar que as regiões de brilho reconhecidas automaticamente não criam cintilação entre frames ou confundem dano com conjuração. Ajustar manualmente apenas os frames problemáticos. As veias luminosas são realces nas regiões de cor existentes, não novas fissuras desenhadas em todos os frames. A aura separada é a aproximação nativa do conceito aprovado.
6. Testar fundo frio e quente, múltiplos inimigos e resolução real. Os três níveis precisam ser legíveis sem depender unicamente de cor; usar padrões de ataque, aura e demais feedbacks. Preservar HUD, desempenho e legibilidade dos projéteis. Registrar evidências antes de considerar os gates aprovados.

## QA local
21 atlas (7 por tier), 14 máscaras de emissão, 4 atlas de aura. Basic idêntico em pixels RGBA às fontes. Dimensões e canal alfa exatos em todos os atlas recoloridos; pixels transparentes, branco original e três cores verdes do Xamã preservados. A pupila luminosa é identificada por heurística sobre os pixels originais; revisão visual de amostras concluída, mas a estabilidade em todas as animações e a integração no Godot ainda precisam de playtest. Nenhum arquivo do repositório foi alterado.
