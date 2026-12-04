# Autenticação local Godot MCP (servidor Node ↔ addon)

> **Instalação, versão, hashes e recuperação reproduzíveis: [godot-mcp-local.md](godot-mcp-local.md)** (`tools/mcp/`). Os scripts citados abaixo em `<TOOLS>godot-mcpscripts` (`activate-auth`, `verify-auth`, `auth_e2e`) são o caminho histórico desta máquina; `tools/mcp/verify-auth.ps1` é o equivalente versionado.

**Estado: ATIVADA no editor real (etapa 4).** O editor anterior foi encerrado pelo usuário; `activate-auth.ps1` instalou o addon com
autenticação e apontou o MCP `godot` para o build com auth; o projeto foi reaberto e verificado:

| Verificação (editor real) | Resultado |
|---|---|
| Listener da 6505 | **único**: `TCP 127.0.0.1:6505 LISTENING`; 0 em `0.0.0.0` e `[::]` |
| Servidor legítimo | autentica e roda comandos (`project=O Misterio das Cartas`, 126 ferramentas, `connected_clients:1`) |
| Comando **sem autenticar**, com `Origin: http://evil.example` | nenhum resultado; desconectado (4401) |
| Token **errado** | rejeitado (`Godot rejected authentication`) |
| Token em linhas de comando de processos / em arquivos do projeto e no `HEAD` | **ausente** (busca literal; o valor nunca é impresso) |

Incidente: o 1º `activate-auth.ps1` abortou no primeiro passo (nada alterado) porque o script foi gravado sem BOM e o PowerShell 5.1
leu o caminho com acento como ANSI; regravado com BOM UTF-8 e repetido com sucesso. Efeito colateral esperado: clientes MCP **sem**
autenticação (plugin antigo em sessões abertas antes) passam a ser recusados; abra uma sessão nova do Claude Code.

## Modelo de ameaça

Qualquer cliente que alcance a porta controla o editor (criar/editar scripts GDScript, executar o jogo) ⇒ execução de
código. Atacantes considerados: outra máquina da rede (resolvido por `127.0.0.1`), **outro processo local** e uma
**página web** abrindo `ws://127.0.0.1:6505` (WebSocket não tem same-origin policy).

## Validação de `Origin` (investigada — evidência)

Teste no Godot 4.7.2: cliente Node com `Origin: http://evil.example` ⇒ a conexão foi **aceita** e, no lado servidor,
`WebSocketPeer.handshake_headers = []`, `get_selected_protocol() = ""`. A API não expõe os cabeçalhos da requisição de
handshake do servidor, e `accept_stream` consome o handshake sem permitir inspeção prévia; `StreamPeerExtension` (única
forma de interpor um wrapper) não é implementável em GDScript. **Conclusão: validar `Origin` no handshake é impossível em
GDScript puro** (só com GDExtension/C++). Controle adotado: **nenhuma operação privilegiada antes da autenticação** — uma
página web consegue abrir o socket, mas não consegue provar o token (`Origin` malicioso testado: T2).

## Protocolo (HMAC-SHA256, desafio–resposta mútuo)

```
Godot → MCP : {"type":"auth_challenge","nonce":SN,"auth":"hmac-sha256-v1"}          (SN = 32 bytes aleatórios, por conexão)
MCP → Godot : {"type":"auth","client_nonce":CN,"response":HMAC(token,"client|"+SN+"|"+CN)}
Godot → MCP : {"type":"auth_ok","server_proof":HMAC(token,"server|"+SN+"|"+CN)} + welcome   (o servidor verifica a prova)
falha       : {"type":"auth_error"} + close(4401)
```
O token **nunca** trafega; só HMACs de nonces novos ⇒ sem replay; a prova do servidor impede que um listener "intruso"
na porta receba comandos (e que um addon sem auth seja aceito: `welcome` antes de `auth_ok` ⇒ cliente recusa). Compatibilidade
cruzada Node↔GDScript garantida por vetores de resposta conhecida nos dois lados (`tests/auth.test.ts` e `tests/test_mcp_auth.gd`).

Endurecimento no addon: **falha fechada** (sem token ⇒ o servidor nem inicia); `_handle_message` descarta qualquer coisa de
cliente não autenticado (defesa em profundidade); pré-auth só aceita 1 mensagem `auth` de ≤ 1024 bytes e JSON válido;
timeout de 5 s; comparação em tempo constante; **5 falhas em 60 s ⇒ bloqueio de 30 s** de novas conexões; `connected_clients`
conta só autenticados; nada de nonce/prova/token é logado.

## Credencial

`%LOCALAPPDATA%\godot-mcp\auth_token` — 32 bytes aleatórios (CSPRNG) em hex, **sem newline**, ACL reduzida ao seu usuário,
criado por `<TOOLS>\godot-mcp\scripts\generate-token.ps1` (não imprime o valor; `-Force` rotaciona). Fora de
qualquer repositório; nunca em argumento de linha de comando nem variável de ambiente (`GODOT_MCP_TOKEN_FILE` carrega só um
**caminho**, usado nos testes). Ambos os lados leem o mesmo arquivo. **O token real já foi criado** e testado.

## Evidências (ambiente isolado: editor headless do testbed, porta 6599)

| # | Caso | Resultado |
|---|---|---|
| T0 | addon sem token | **nenhum listener** (falha fechada) |
| T1 | servidor legítimo | autentica e executa `connection.status` |
| T2 | comando sem autenticar, com `Origin: http://evil.example` | nenhum resultado; desconectado (4401) |
| T3 | resposta inválida | `auth_error`, sem `auth_ok`, 4401 |
| T4 / T5 | pacote > 1 KB / JSON malformado antes de autenticar | rejeitado (4401) |
| T6 | peer mudo | derrubado em ~5,0 s |
| T7 | legítimo após as falhas | continua funcionando |
| T8 | prova válida capturada e **reenviada** em nova conexão | rejeitada; handshake manual válido prova também o servidor |
| T9 | servidor com token errado | rejeitado |
| T10 | 5 falhas seguidas | legítimo recusado durante o bloqueio; **volta após ~30 s** |
| — | varredura de segredos | token, nonces e qualquer string de 64 hex **ausentes** dos logs do Godot; token ausente das linhas de comando |
| — | servidor Node | 16 testes novos (vetores, token ausente/curto sem eco do segredo, addon antigo, "rogue listener", desafio inválido, mudo) — **806/806** vitest passam, `tsc` e eslint limpos; um bug real (timeout não valia com socket aberto) foi achado pelos testes e corrigido |
| — | caminho real | token real no caminho padrão (sem variáveis) + editor isolado: `connected:true`, 126 ferramentas |

Script de repetição: `…\godot-mcp\scripts\auth_e2e.mjs` (≈ 2,5 min, inclui as esperas de 61 s e 31 s).

## Ativação (procedimento — já executado)

1. **Salve e feche** o Godot do jogo.
2. `powershell -File <TOOLS>\godot-mcp\scripts\activate-auth.ps1` — recusa rodar com o editor aberto; garante o
   token; faz backup e troca `addons/godot_mcp/plugin.gd` (+ `mcp_auth.gd`); aponta o MCP `godot` para o build com auth.
3. Abra o projeto no Godot e rode `…\scripts\verify-auth.ps1` (somente leitura: `netstat` só com `127.0.0.1:6505` +
   testes de autenticação no editor real). Inicie uma **nova sessão** do Claude Code.

## Rollback da autenticação

`claude mcp remove godot -s user` e `claude mcp add --scope user godot -e GODOT_MCP_PORT=6505 -e GODOT_MCP_HOST=127.0.0.1 -- node
<TOOLS>/godot-mcp/server-0.1.0-dd8d105-deps1/dist/index.js`; restaurar `plugin.gd` do backup
`<BACKUPS>\godot_mcp-addon-pre-auth-<data>\` (ou de `auth-dev\addon\plugin.gd.bind-only-baseline`) e remover
`mcp_auth.gd`. O token pode ser apagado sem efeito colateral.

## Limitações

* O token protege contra clientes que **não** o leem; um processo **do seu usuário** pode ler o arquivo (mesmo limite de
  qualquer segredo local). Não protege contra malware já executando como você.
* Sem TLS (loopback). Sem rotação automática. Origin não validável (acima).
* O servidor MCP e o addon precisam ser atualizados juntos; versões sem auth são recusadas pelo cliente novo (falha fechada).
