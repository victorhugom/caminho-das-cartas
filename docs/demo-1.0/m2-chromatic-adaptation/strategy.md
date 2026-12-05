# M2 — Adequação cromática: estratégia preliminar (V2.2)

Status: **PROPOSTA de estratégia — nada executado, nenhum asset tocado.** Começa **só depois** da aprovação do M1 **e** de receber a paleta oficial (X-1). Decisões: D-42 em [../decisions.md](../decisions.md).

## 0. Finalidade funcional da paleta (D-61, registrada em 2026-12-04, por observação de playtest)
A troca de paleta **não é só estética**; ela serve ao design de combate. Hoje os tons **avermelhados do chão** competem visualmente com os **inimigos vermelhos** do Mundo do Vazio. A nova paleta oficial da animação, com **predominância de azuis profundos**, deve favorecer:
* **contraste** entre inimigos e cenário;
* **destaque do Maguinho**, com o casaco amarelo;
* **legibilidade dos projéteis**;
* **identificação imediata das ameaças**;
* **hierarquia visual** durante o combate.

Consequência para os critérios (§4, a detalhar quando a paleta chegar): além das verificações de forma, medir **razão de luminância/ΔE** inimigo × fundo, projétil × fundo e jogador × fundo, antes e depois, nos mesmos cenários visuais. **Preservar** desenhos, sprites e estilo; **nada é recolorido nesta etapa** e o M2 não foi iniciado.

## 1. Princípio [V2.2]
A paleta oficial da animação já está definida. **Preservar integralmente** estilo, desenhos, silhuetas, proporções, sprites e animações. Recolorir preferencialmente por **palette swapping automatizado**. **Não inventar paleta substituta**: se a paleta oficial não estiver disponível, o marco **para** e registra a dependência (X-1 do roadmap: **hoje indisponível no repositório**).

## 2. O que já se sabe (leitura, amostra pequena)
* ~2.325 PNGs sob `assets/`; a maior parte são pacotes externos de baralho/tileset (`external_resources`) e folhas grandes. Uma amostra de 60 arquivos pequenos (inimigos, jogador, cartas, GUI, props, NPC; folhas > 1 MP excluídas) mostrou **pixel art de poucas cores** (mediana de 3–14 cores por arquivo) e **só 7 de 60 com alfa parcial** (anti-aliasing), com 34 em modo indexado (`P`).
* Leitura: o swap por mapeamento exato de cores deve cobrir a maioria; arquivos com gradiente, anti-aliasing ou muitas cores (ex.: um NPC com 632 cores; folhas grandes) exigirão mapeamento por **faixa/luminância** e revisão visual. **Isso é amostra, não inventário**: o inventário completo é a primeira entrega do M2.

## 3. Etapas e entregas
| # | Entrega | Detalhe |
|---|---|---|
| 1 | **Inventário cromático** (B-40) | script somente-leitura: por arquivo, cores únicas e frequência, modo, alfa parcial, dimensões e grade; classificado por uso (somente o que **aparece na demo**: Vazio, jogador, inimigos, chefe, cartas, HUD, projéteis); saída em CSV/Markdown fora de `assets/` |
| 2 | **Tabela de correspondência** | cor de origem → cor da paleta oficial, **por função** (fundo, silhueta, destaque, luz, UI); proposta automática por proximidade perceptual (CIELAB/ΔE) **para sua revisão**, nunca aplicada sem aprovação; casos ambíguos listados |
| 3 | **Script de recoloração em lote** (B-41) | lê a tabela; escreve em **diretório novo** (nunca sobrescreve); determinístico e idempotente; preserva alfa, dimensões, ordem de quadros, nomes; falha se encontrar cor sem mapeamento |
| 4 | **Preservação dos originais** | hashes SHA-256 de todos os originais antes e depois; verificação automática de que nenhum original mudou; saída versionada à parte (decidir Git LFS antes) |
| 5 | **Comparativos antes/depois** (B-42) | pranchas lado a lado por categoria + diferença; **um mapa de verificação de forma**: máscara de alfa idêntica (silhueta intacta) e mesma grade de quadros |
| 6 | **Validação no Godot** | capturas dos cenários visuais existentes com os assets recoloridos (mesmas seeds); contraste inimigo × fundo e projétil × fundo por razão de luminância; versão em escala de cinza; ordem de leitura de gameplay (cartas, crosshair, vida) |
| 7 | Troca controlada | só depois de aprovado: apontar os recursos para os arquivos novos via MCP (`.tscn`/`.tres` nunca como texto); baselines novos só com sua aprovação |

## 4. Critérios objetivos (testáveis)
* originais: 0 bytes alterados (hash) · mesmas dimensões, mesmo canal alfa **binário idêntico** (silhueta), mesmos quadros · toda cor de saída ∈ paleta oficial (+ transparente) · script idempotente (2ª execução gera arquivos idênticos) · razão de contraste entre inimigos/projéteis e fundo ≥ limite acordado com você (não invento o número agora) · G5/G6 revisados por você.

## 5. Riscos e decisões a tomar com você
* Cores da paleta **insuficientes** para sombras/gradientes existentes ⇒ achatamento visível (R-T7). Mitigação: tabela por faixa de luminância, amostra em 3 arquivos antes do lote.
* Efeitos em shader (`utils/`) e partículas coloridas por código (`CombatFx`, `AimCrosshair`) **não** são PNG: entram num inventário à parte (cores definidas em código).
* O amarelo do Maguinho (V2.1) é preservado **a menos que a paleta oficial o defina**; decisão sua.
* Decidir: qual conjunto entra primeiro (recomendo uma sala do Vazio + jogador + um inimigo como amostra, depois o lote).
* Pergunta objetiva que bloqueia tudo: **onde está a paleta oficial** (arquivo/valores)? (X-1)

## 6. Investigação de leitura da paleta oficial (2026-12-04) — D-58
Você informou que a paleta oficial existe no **projeto paralelo da animação**. Busquei **somente leitura** em `D:` e `E:` (nomes de pasta e arquivos de paleta; nada foi aberto além de metadados e de um arquivo de 358 bytes). **O projeto da animação (motor de animação) não foi encontrado no ambiente local.** Nenhuma referência a "paleta oficial" existe na documentação do projeto além das minhas próprias menções.
Candidatos encontrados — **todos antigos, NENHUM tratado como oficial**:

| Local | O que é | Data | Observação |
|---|---|---|---|
| `aprendendoGodot (GIT)/assets/player/palleta de cor 1.aseprite` (**rastreado neste repositório**) | indexado 16×2 px, 28 cores | 2024-10-26 | paleta do próprio jogo (início do projeto) |
| `…/O Mistério das Cartas/aprendendoGodot-main/assets/paleta de cor 1.aseprite` e `…/assets/old/pres/palleta de cor 1.aseprite` | cópias antigas do mesmo arquivo | 2024-10 | idem |
| `…/O Mistério das Cartas/media/Exploração de ID visual.ai` e `.jpg` (e uma cópia em `Caipirinha Interactive/`) | exploração de identidade visual | 2024-11-16 | referência visual, não é arquivo de paleta |
| `…/media/Anim 1/` (`maguinho pegando a carta.kra`, trailer `.mp4`) | animação/trailer de 2024 | 2024-11-25 | **não** é o projeto da animação dos 4 episódios; um `.kra` guarda cores, mas não foi aberto |
| `E:\Trabalho e Arte\Desenhos - Pinturas\O Mistério das Cartas\{concept,media}` | cópia dos mesmos `concept/` e `media/` | 2024-11 | idem |
| `…/Desenhos - Pinturas/0 - Arquivo/2020/11 - Novembro/paleta.psd` | paleta de 2020 | 2020 | provavelmente sem relação; não aberto |

Outros arquivos de paleta achados em `E:\Trabalho\…` pertencem a trabalhos de identidade visual de clientes e **foram ignorados** (fora do escopo). Pergunta objetiva: **qual é o caminho do projeto da animação** (ou o arquivo/valores da paleta oficial)? Sem isso o M2 não começa.

### 6b. Segunda busca (2026-12-05, só leitura): o projeto da animação continua NÃO encontrado
Pedido do usuário: localizar o projeto paralelo da animação e documentos de direção de arte/paleta oficiais do Mundo do Vazio. Varridos: raízes de `D:`, `E:`, `C:\Users\mateo` (Documents, Downloads, OneDrive, Desktop), `D:\Dev\Gamedev` inteiro, `D:\Projetos`, e em `E:\Trabalho e Arte\Desenhos - Pinturas` as pastas `Projetos`, `0 - Arquivo\2025`, `2026`, `O Mistério das Cartas`, `4 - Site souopres.art.br`. Critérios: nomes `*palet*`, `*palette*`, `*.gpl`, `*.aseprite`, `*.ase`, `*.hex`, `*.kra`, nomes com mistério/cartas/maguinho/anima/vazio. (Uma varredura ampla com `dir /s` não produziu saída útil e foi descartada; vale a de nomes acima.)

| Achado | Origem/evidência | Status |
|---|---|---|
| `E:\Trabalho e Arte\Desenhos - Pinturas\O Mistério das Cartas\{concept,media}` (modificada 2026-11-25) | **cópia reorganizada** do mesmo `media/` e `concept/` de `D:\Dev\Gamedev\O Mistério das Cartas` (mesmos arquivos: `Anim 1\*.kra`, trailer, `Exploração de ID visual.ai`, `itch io cover.psd`), 2024/2025 | antigo, **não oficial** |
| `...\4 - Site souopres.art.br\site\img\o-misterio-das-cartas\` (31 `.webp` de 2026-11-25: `01..10-1800/900`, `11..15-pixel`, `capa`, `topo-*`) | imagens de vitrine do site do portfólio; **referência visual**, não arquivo de paleta | **só com a sua confirmação** de que vêm da animação |
| `...\Projetos\Exposição do Costelão\Digital\O Maguinho e o Monstro.png` e `Video 2 - Jogo O Mistério das Cartas.mp4` (2025) | arte promocional | antigo, não oficial |
| `assets\paleta de cor 1.aseprite` (e cópias) | 28 cores, 2024-10 | antigo, não oficial (D-58) |
| nenhum `.gpl/.pal/.hex/.ase` nem documento de direção de arte do Mundo do Vazio | — | **não existe localmente** |

Conclusão: **nenhum arquivo local pode ser tratado como a paleta oficial.** Para continuar o M2 preciso do caminho do projeto da animação (ou do arquivo da paleta/guia de cor, ou das imagens oficiais de onde extraí-la, com a sua confirmação). Não invento paleta.
