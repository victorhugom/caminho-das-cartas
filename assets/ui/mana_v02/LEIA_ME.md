# OMDC - Orbes de mana V02 (proposta para playtest)

Asset nativo RGBA, 24 x 24 px por celula, 11 celulas horizontais, atlas 264 x 24 px, sem espacamento. O frame 0 representa vazio; frames 1 a 10 correspondem aos 10 niveis de energia (10% a 100%). A energia cresce do centro para fora; a moldura e o alfa nao variam. A fonte de paleta e silhueta e mana.png do pacote omdc_atributos_v05_completo.zip no Handoff Mestre V22. O interior foi redesenhado pixel a pixel por codigo. Proposta nova, nao aprovada visualmente nem testada no Godot.

## Integracao
- Importar apenas mana_carga_11frames.png (ou os PNGs individuais, nao ambos) para o componente ManaOrbs. Usar filtro nearest, sem mipmaps, escala e espacamento consistentes com a HUD atual.
- Ler diretamente o saldo fracionario real do ManaPool. Para a unidade i (indice zero), f = clamp(mana_atual - i, 0, 1). Frame 10 se f >= 1; caso contrario floor(f * 10), limitado a 0..9. Se necessario, estabilizar erros de ponto flutuante somente conforme a regra de disponibilidade do proprio ManaPool. Nunca indicar cheio antes de a unidade estar realmente disponivel. O frame acompanha o recurso, nao um timer independente.
- Sem shader de preenchimento, mascara radial, sobreposicao escura ou tween de opacidade. Trocar o frame quando o indice mudar. Manter a animacao de expansao de capacidade e os feedbacks de mana insuficiente, desde que nao ocultem o estado real.
- Exibir somente as 3 a 10 unidades desbloqueadas. Preservar regen, custos, capacidade, consumo e cooldown. Pausa e modificadores de regen devem ser refletidos naturalmente pelo saldo real.
- Validar 0%, 10%, 50%, 90%, 100%, consumo de varias unidades, regen acelerada, pausa, capacidade nova vazia e 10 orbes na HUD.
- Prancha e GIF sao previews ampliados; nao importar como texturas. O GIF usa 200 ms entre estados e pausa final somente para demonstracao.
- gerar.py permite reproduzir com Pillow. QA: 11 frames distintos, alfa e moldura identicos, area de energia crescente. Nao houve teste de engine.
