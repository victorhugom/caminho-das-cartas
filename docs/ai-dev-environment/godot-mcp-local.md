# Godot MCP — infraestrutura local (instalação, versão, autenticação, recuperação)

O Godot MCP é a ponte que deixa o Claude Code operar o editor (126 ferramentas). É **infraestrutura local de desenvolvimento**:
`addons/godot_mcp/` está no `.gitignore`, **nunca** é versionado/enviado ao remoto nem vai nas builds (filtro de exportação). Tudo
para reconstruí-la em qualquer máquina está versionado em `tools/mcp/`.

## O que é, e de onde vem (versão)

| Parte | Origem / versão |
|---|---|
| Upstream | `signalcompose/godot-mcp` **0.1.0**, commit **`dd8d105e36f7fd39945fa636b9e1945784d9e580`** (`tools/mcp/UPSTREAM.txt`) |
| Servidor (Node, stdio) | `mcp-server` do upstream + `tools/mcp/server-auth.patch` (cliente autenticado; 16 testes) + `tools/mcp/package-lock.json` (SDK 1.32.2, ws 8.23.1, zod 3.25.76; 30 → 8 vulnerabilidades, sem `--force`) |
| Addon do editor | `godot-plugin/addons/godot_mcp` do upstream + `tools/mcp/addon-auth.patch` (**escuta só em `127.0.0.1`** + autenticação HMAC; falha fechada sem token) |
| Token | arquivo por usuário (`%LOCALAPPDATA%\godot-mcp\auth_token`), 32 bytes aleatórios, ACL só do usuário; nunca em repositório, log ou argumento |
| Hashes esperados | `tools/mcp/EXPECTED.sha256` (8 arquivos, independente de fim de linha) |

Reprodutibilidade **provada**: `setup.ps1 -DryRun` clona o upstream no commit pinado (verificado), aplica os patches e confere os 8 hashes
(`VERIFIED: 8 patched files match EXPECTED.sha256`), e os arquivos **instalados** nesta máquina têm exatamente esses hashes.

## Instalar (qualquer máquina)

Pré-requisitos: Git, Node ≥ 20, Claude Code (`claude`), Godot 4.7.x. Nada é instalado globalmente além do registro MCP de usuário.

```powershell
.\tools\mcp\setup.ps1 -DryRun     # opcional: prova a reprodução por hash, sem instalar nada
.\tools\mcp\setup.ps1             # clona, aplica patches, verifica, builda (npm ci + tsc + vitest), instala o addon,
                                  # cria o token e registra o MCP "godot" (escopo usuário)
```

Depois: abra o projeto, **Project Settings → Plugins → Godot MCP → Enable**. Isso altera só o seu `project.godot` local: **não commite esse hunk**
(`tools\git_groups.ps1` o lista como "local-only"). Rode `.\tools\mcp\verify-auth.ps1` e abra uma **sessão nova** do Claude Code.
O primeiro `setup.ps1` baixa as dependências npm pinadas (`npm ci`); o `-DryRun` não baixa nada além do clone do upstream.
Pastas de trabalho (servidor buildado, evidências) ficam em `<TOOLS>` (configurável; ver README), fora do repositório.

## Autenticação (resumo; detalhes e evidências em [mcp-auth.md](mcp-auth.md))

Desafio–resposta HMAC-SHA256 **mútuo** com nonces novos por conexão (o token nunca trafega; sem replay; o servidor também prova o token).
Nenhum comando é aceito antes de autenticar; pacote pré-autenticação ≤ 1 KB; timeout de 5 s; 5 falhas em 60 s ⇒ bloqueio de 30 s.
`Origin` não é validável em GDScript (provado): a defesa é a autenticação. Estado verificado no editor real: único listener
`127.0.0.1:6505`; cliente legítimo autentica; sem autenticar e token errado são recusados.

## Verificar a qualquer momento

```powershell
.\tools\mcp\verify-auth.ps1                          # loopback-only + 3 testes de autenticação (somente leitura)
.\tools\run_tests.ps1 -Path res://tools/mcp/tests    # testes do código de autenticação do addon (5; exigem o addon instalado)
```

## Recuperação

| Situação | O que fazer |
|---|---|
| MCP não conecta após reiniciar o editor | `verify-auth.ps1`: sem listener ⇒ plugin desabilitado ou **token ausente** (falha fechada: rode `tools\mcp\generate-token.ps1`); listener em `0.0.0.0` ⇒ addon antigo carregado, reinicie o editor |
| "Too many authentication failures" | espere 30 s; clientes MCP antigos/sem token geram falhas: feche essas sessões |
| Girar o token | `tools\mcp\generate-token.ps1 -Force`; reinicie o editor e abra uma sessão nova |
| Addon corrompido ou alterado | apague `addons/godot_mcp` e rode `setup.ps1` (reinstala do upstream pinado; recusa sobrescrever uma pasta de servidor existente) |
| Voltar a um servidor **sem** autenticação | só diagnóstico e **inseguro**: o upstream puro escuta em todas as interfaces e expõe o editor à rede |
| Remover tudo | `claude mcp remove godot -s user`, desabilitar o plugin, apagar `addons/godot_mcp`, a pasta do servidor em `<TOOLS>` e o token |
| Atualizar o upstream | nova pasta versionada: atualizar `UPSTREAM.txt`, refazer os patches contra o novo commit, `setup.ps1 -WriteExpected`, revisar e testar; nunca `npm audit fix --force` |

## Limites

Token legível por qualquer processo do seu usuário; sem TLS (loopback); servidor e addon precisam ser da mesma geração (o cliente novo recusa addon sem
autenticação: falha fechada); `zod` (1 vulnerabilidade alta, correção só na v4) é um risco aceito e justificado em [mcp-and-dependencies.md](mcp-and-dependencies.md).
Os scripts antigos em `<TOOLS>\godot-mcp\scripts` (`activate-auth`, `auth_e2e`...) foram o caminho histórico; `tools/mcp/` é a versão reproduzível.
