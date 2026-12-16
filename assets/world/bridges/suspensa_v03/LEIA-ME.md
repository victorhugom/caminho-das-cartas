# OMDC — Pontes Suspensas V03

## Estado e precedência
Produção raster nativa, candidata à aprovação artística. O conceito aprovado é a ponte de madeira com cordas, suspensa sobre o Vazio; não usar pilares de sustentação, pedras ou ilhas intermediárias para apoiar curvas. Após aprovação, este kit complementa/substitui o estudo de ponte de madeira V02 conforme a integração. Não substituir a topologia do mapa. Nenhuma alteração no repositório.

## Recursos de produção
- `ponte_suspensa_atlas.png`: RGBA de 480 × 288 px; 15 módulos de 96 × 96 (3 × 3 células de 32 px). Sem textos, fundo ou linhas de grade. Cada abertura do tablado tem largura geométrica de 60 px, antes de descontar as cordas e margem de navegação.
- `mascara_caminhavel.png`: imagem L de mesmas dimensões e organização. Branco = região sugerida para navegação; preto = exterior. Margem de 5 px para os lados fechados, não nas portas abertas. Não é uma colisão pronta para Godot.
- `manifest.json`: IDs, retângulos em pixels, coordenadas de atlas em células 32, portas N/E/S/O, ancoragem em ilha, bitmask e ponto central. E = leste, O = oeste.
- `montagem_exemplo.json`: posicionamento do teste visual, coordenadas em células de 32 px, relativo à origem do tablado. Não é o mapa mestre do jogo.
- `fontes/vertical_original.png`: recorte V02 preservado do atlas original, 96 × 160 px, usado para extrair a textura das tábuas. `piso_amostra.png`: base de pedra usada apenas na visualização.
- `gerar.py`: gera atlas, máscara, manifesto e previews com Pillow e NumPy. Não usa gerador de imagens.
- `preview_atlas.png`, `mockup.png`, `mockup_nativo.png`: visualizações, não importar como textura jogável.

## Montagem no Godot
1. Ler o manifesto. Criar fonte de atlas própria, sem substituir `mainTileAsset.tres` ou atlas existentes. Importar em resolução nativa; utilizar filtro Nearest, compressão sem perda e mipmaps desabilitados para pixel art. Ajustar as opções ao renderer/configuração atual do projeto.
2. Cada módulo ocupa um bloco de 3 × 3 células. Opções: região 96 × 96 com `Sprite2D`/`AtlasTexture` posicionada na grade de 32; ou fonte `TileSetAtlasSource` com `texture_region_size` de 32 × 32 e tile de `size_in_atlas` (3,3), verificando a origem e o comportamento da célula na versão instalada. Alternativamente carimbar as nove células de cada módulo. Evitar desenhar uma única peça como se tivesse 32 × 32.
3. Usar âncoras no contato real com a ilha. A direção `landing` identifica a porta para o terreno; `bridge_ports` identifica a porta para os outros módulos. Não colocar barra de corda atravessando passagem. A ancoragem V03 é um acabamento reforçado, não um pilar.
4. Conectar somente portas recíprocas N-S, E-O. Não girar sprites automaticamente: as quatro orientações já estão no atlas. As cordas e postes são peças gráficas; preservar o caminho livre. A máscara é referência para construir colisões laterais e área caminhável; ajustar à hitbox real do Maguinho. Impedir saída para o abismo conforme regras existentes. Validar sobreposição/Y-sort com o jogador.
5. Preservar as ligações do Mundo do Vazio: cinco conexões principais e três opcionais conforme mapa mestre; não criar portais internos. O exemplo visual não muda o level design.
6. Testar no jogo: caminhar nos dois sentidos em todas as curvas, T e cruzamento; verificar colisões e entradas, disparos, leitura dos inimigos, escala e continuidade com as ilhas. Não alterar baselines sem aprovação. Se a escala do jogador exigir, ajustar colisões antes de redesenhar os sprites.

## QA local
15 módulos (2 retas, 4 curvas, 4 Ts, 1 cruzamento, 4 ancoragens). O gerador executou 324 verificações direcionais de pares com portas recíprocas, comparando a linha de pixels RGBA e a borda da máscara. Testou também conectividade 4-vizinhos da máscara do centro a cada porta declarada; o exemplo de montagem foi verificado quanto à reciprocidade das portas. Inspeção visual dos previews em ampliação nearest. Não houve teste de runtime Godot nem validação física das colisões. A textura de madeira é reutilizada; variações de desgaste e acessórios (lanternas/estandartes) não fazem parte deste kit estrutural. Refinar após playtest se necessário.
