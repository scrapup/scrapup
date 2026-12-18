---
name: regra-git-github
description: Git, commits, Pull Requests e GitHub — ativar ao commitar, gerar mensagem de commit, criar PR, revisar PR, interagir com issues, branches ou qualquer operação no GitHub
user-invocable: false
metadata:
  obsidian_identifier: scrapforge:regra-git-github
---


# Git e GitHub

## MCP GitHub (obrigatório)

Para **toda interação com o GitHub** (issues, PRs, repos, branches, commits, releases, code search, users), usar exclusivamente o command `/scrapforge:github`. Nunca usar CLI `gh` ou chamadas HTTP diretas.

O command `/scrapforge:github` define o MCP server, categorias de tools e instruções de uso. Consultar antes de qualquer operação GitHub.

## Regras hard (proibições não-negociáveis)

Estas regras não cedem por iniciativa do agente. Só cedem mediante pedido **explícito e inequívoco** do utilizador (ver Escalation).

- **Coautoria proibida:** commits do agente NUNCA contêm `Co-Authored-By: Claude` nem qualquer trailer que atribua coautoria ao agente. O agente é ferramenta; a autoria é exclusivamente humana. Se um commit existente contiver o trailer, removê-lo (amend/rebase) antes do push — avisando o utilizador quando a remoção exigir force-push.
- **Stage explícito:** proibido `git add .` / `git add -A` ou qualquer forma não-explícita; permitido `git add` apenas dos arquivos que o agente tocou na mudança, listados explicitamente (norma em fluxos autônomos como `/scrapforge:scrapforge-forge`).
- **Sem bypass de hooks:** nunca `--no-verify` por iniciativa do agente.
- **Conventional Commits em PT-BR:** tipo em inglês, descrição em PT-BR, imperativo presente, máximo 100 chars.
- **PR em Draft:** PRs sempre em modo **Draft** via command `/scrapforge:github`.

## Branch de destino

Não há valor fixo. Ancorar a decisão na **inspeção do repositório atual** (branch default do remoto / convenção do projeto), nunca num padrão hardcoded:

| Contexto | Branch de destino |
|----------|-------------------|
| Plugin scrapforge (este repo) | `main` |
| Projetos-alvo Ironclad | `development` (convenção da stack) |
| Indeterminado | inspecionar branch default do remoto (`git remote show origin` → "HEAD branch") ou perguntar |

Nunca direcionar para `main`/`master` num projeto-alvo, nem para `development` no plugin, sem confirmar a convenção do repo corrente.

## Delegações (skills)

| Contexto | Skill |
|----------|-------|
| Gerar ou revisar mensagem de commit / executar `git commit` | /scrapforge:commit-message (validar mensagem, executar sem pedir aprovação prévia da mensagem) |
| Criar, validar, avaliar ou revisar PR | /scrapforge:expert-pull-request |
| Tom dos comentários de PR (CNV) | /scrapforge:cnv |

## Checklist de conformidade

Antes de concluir qualquer operação Git/GitHub, verificar (cada item é observável):

- [ ] Mensagem de commit em Conventional Commits PT-BR (tipo EN, descrição PT-BR, ≤100 chars).
- [ ] Commit sem `Co-Authored-By: Claude` nem trailer de coautoria do agente.
- [ ] Stage explícito dos arquivos tocados; nenhum `git add .` / `git add -A`.
- [ ] Sem `--no-verify` por iniciativa do agente.
- [ ] PR criada em modo **Draft**.
- [ ] Branch de destino correto para o repo corrente (verificado por inspeção, não assumido).

## Escalation (conflito regra hard vs instrução do utilizador)

- Uma regra hard só cede mediante pedido **explícito e inequívoco** do utilizador (ex.: "force-push neste branch", "commit com este trailer").
- Instrução **ambígua** que pareça colidir com uma regra hard → não agir; perguntar ao utilizador antes.
- Operação destrutiva derivada (force-push, amend de commit já publicado) → avisar o utilizador antes de executar.
