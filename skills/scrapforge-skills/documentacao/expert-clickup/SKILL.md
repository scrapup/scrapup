---
name: expert-clickup
description: "Padrao para interacao com o ClickUp. Sincroniza User Stories e Tarefas a partir de `tasks.md` ou `single-tasks.md` (artefatos scrapforge-blueprint) com o ClickUp. Use quando o utilizador pedir qualquer interacao com o ClickUp: cadastrar historias, sincronizar tasks, criar historias, sync ClickUp, carregar backlog, ou operacoes no ClickUp. Sempre cadastrar tarefas e historias em Squad Revenue."
metadata:
  obsidian_identifier: scrapforge:expert-clickup
---

# Expert ClickUp — Sincronizacao de Backlog SDD com ClickUp

**Utilizador:** a pessoa que solicitou a interacao com o ClickUp no Claude Code — a quem o agente dirige perguntas e pedidos de confirmacao. Para a definicao completa do papel do utilizador, ver a skill /scrapforge:perfil-utilizador.

## Contexto padrao: Squad Revenue

**Squad Revenue** e o espaco/folder padrao. Todas as tarefas e User Stories devem ser cadastradas em **Squad Revenue**. A sprint corrente da Squad Revenue e a list de destino quando se sincroniza backlog.

Identificadores (extraidos da URL da sprint corrente):

| Identificador | Valor | Uso |
|---|---|---|
| **Team ID** | `30983694` | Workspace ClickUp |
| **Folder ID (Squad Revenue)** | `55140870` | Project/folder onde cadastrar (parametro `pr` na URL) |
| **List ID (sprint corrente)** | Obter sempre em runtime | **Sempre recuperar** a sprint corrente em Squad Revenue (via `clickup_get_workspace_hierarchy` no folder Squad Revenue). Se nao localizar a sprint correta, **informar ao utilizador e interromper a integracao** — nao prosseguir com cadastro. |
| **URL de referencia (sprint)** | `https://app.clickup.com/30983694/v/l/6-901325973338-1?pr=55140870` | Referencia da sprint Squad Revenue (para contexto); o list_id efectivo deve ser obtido na etapa 3. |

Na etapa 3 (Detectar Sprint Atual), o agente deve **sempre** obter a list da sprint corrente dentro de Squad Revenue. Se a sprint correta nao for localizada, informar ao utilizador e **interromper a integracao** (nao cadastrar items).

## Overview

Cadastre **User Stories** e **Tarefas** no ClickUp a partir dos artefatos **`tasks.md`** (fluxo completo SDD) ou **`single-tasks.md`** (fluxo incremental, ate **5** Tarefas) produzidos no padrao da skill /scrapforge:scrapforge-blueprint, garantindo reflexo fiel no ClickUp, hierarquia Scrum (Epico > User Story > Tarefa) e deduplicacao.

Principio central: **O artefato de backlog SDD (`tasks.md` ou `single-tasks.md`) e a fonte da verdade. O ClickUp e o reflexo operacional.**

## Idioma

Todo conteudo produzido por esta skill — descricoes de User Stories, Tarefas, relatorios, inventarios e mensagens ao utilizador — deve ser redigido em **Portugues do Brasil (PT-BR)**.

| Regra | Detalhe |
|-------|---------|
| **Idioma padrao** | Portugues do Brasil (PT-BR) para todo texto produzido e cadastrado no ClickUp |
| **Termos tecnicos em ingles** | Manter em ingles: endpoint, deploy, stage, commit, push, branch, merge, cache, middleware, DTO, pipeline, build, hook, draft, thread, sprint, backlog |

Termos tecnicos consagrados em ingles **nao** devem ser traduzidos — usar a forma original sem italico nem aspas (ex.: "o deploy foi promovido para stage", "o endpoint de healthcheck").

## Quando Usar

- Apos `tasks.md` aprovado (fluxo completo SDD) ou `single-tasks.md` aprovado (fluxo incremental SDD, **ate 5 TF**) para cadastrar no ClickUp
- Para sincronizar novas User Stories ou Tarefas adicionadas ao artefato de backlog SDD
- Para atualizar items existentes no ClickUp a partir de alteracoes no `tasks.md` / `single-tasks.md`
- Para promover US/TF **ja existentes** do Backlog para a sprint corrente (sem recriar), seguindo a secao **Home list, workflow de status e promocao para Sprint**

**Nao usar para:** criar Epicos (responsabilidade do time de PM) ou gerenciar status de items fora do fluxo de sync/promocao documentado nesta skill.

**Gatilho:** qualquer pedido de interacao com o ClickUp — "cadastrar historias no ClickUp", "sync ClickUp", "sincronizar tasks", "carregar backlog", "criar historias no ClickUp", ou referencias ao `tasks.md`, `single-tasks.md` / pasta da feature. Esta skill e o **padrao** para interacao com o ClickUp.

## Pre-requisitos

1. Artefato fonte existente e aprovado pelo utilizador, produzido no padrao **/scrapforge:scrapforge-blueprint**:
   - **`tasks.md`:** Fase 3 do fluxo completo (apos `spec.md` e `plan.md` aprovados), **ou**
   - **`single-tasks.md`:** fluxo incremental (sem spec/plan), com **no maximo 5** Tarefas (`#### TF-`). Se o ficheiro tiver mais de 5 TF, **nao** sincronizar — devolver ao fluxo completo SDD.
2. Epico ja cadastrado no ClickUp pelo time de PM
3. MCP `mcp-clickup` configurado e acessivel

## Criterio observavel: fonte "SDD aprovado"

A deteccao de modo (confirmacao por US vs excecao sem `AskUserQuestion`) depende de classificar a fonte como **SDD aprovado**. O criterio e **determinístico** e exige **todas** as condicoes abaixo — se qualquer uma falhar, tratar como **fonte nao-SDD** (modo interativo, confirmar cada US):

1. **Nome do ficheiro** e exatamente `tasks.md` (fluxo completo) ou `single-tasks.md` (fluxo incremental).
2. **Marcadores do blueprint presentes:** o ficheiro contem o cabecalho `**Epico:**` e pelo menos uma US no padrao `## US-XX:` / `## [US-XX]:` com Tarefas `#### TF-XX-YY:` (estrutura produzida por /scrapforge:scrapforge-blueprint).
3. **Limite incremental:** se `single-tasks.md`, no maximo **5** Tarefas (`#### TF-`); acima disso, **nao** e fonte SDD valida — devolver ao fluxo completo.

Na duvida (nome diverge, marcadores ausentes, rascunho manual ou outro ficheiro), classificar como **nao-SDD** e usar o modo interativo. Esta classificacao e a unica autoridade para os ramos "modo SDD" das etapas 6 e o gate de Restricoes.

## Hierarquia ClickUp (Scrum)

| Nivel | Quem cria | Como sincroniza |
|---|---|---|
| **Epico** | Time de PM | **Recebido** — esta skill apenas referencia, nunca cria |
| **User Story** | Esta skill | Cadastrada com `task_type: "User Story"` + campo "Pontos sprint" na List da Sprint atual |
| **Tarefa** | Esta skill | Cadastrada como Subtask da User Story (sem Story Points) |

## Dependencias

- **Skill:** /scrapforge:scrapforge-blueprint — produz o `tasks.md` ou `single-tasks.md` consumido por esta skill
- **Skill:** /scrapforge:cnv — tom e estilo de comunicacao nas descricoes de US e Tarefas (lidas por destinatarios)
- **MCP:** `mcp-clickup` — todas as operacoes no ClickUp sao via tools MCP
- **CLI local:** `plantuml` — renderiza diagramas PlantUML em PNG para upload como attachment no ClickUp
- **CLI local:** `devtunnel` — fallback para upload de arquivos grandes via URL temporaria (requer `DOTNET_BUNDLE_EXTRACT_BASE_DIR=/tmp/devtunnel-extract`)

## MCP Tools Utilizadas

Todas as operacoes no ClickUp sao via as tools do MCP `mcp-clickup` (`mcp__mcp-clickup__*`).

| Operacao | Tool | Parametros-chave |
|---|---|---|
| Buscar Epico | `clickup_get_task` | `task_id` (extraido do link) |
| Listar hierarquia | `clickup_get_workspace_hierarchy` | `space_ids`, `max_depth: 2` |
| Buscar duplicatas | `clickup_search` | `keywords`, `filters.asset_types: ["task"]` |
| Criar User Story | `clickup_create_task` | `name`, `list_id`, `task_type: "User Story"`, `markdown_description`, `priority`, `custom_fields` |
| Criar Tarefa | `clickup_create_task` | `name`, `list_id`, `parent` (id da US), `markdown_description` |
| Atualizar item | `clickup_update_task` | `task_id`, campos a alterar |
| Vincular ao Epico | `clickup_add_task_link` | `task_id` (US), `links_to` (Epico) — relacao bidirecional |
| Anexar diagrama | `clickup_attach_task_file` | `task_id`, `file_name`, `file_data` (base64) **ou** `file_url` (via devtunnel fallback) |
| Mover home list | `clickup_move_task` | `task_id`, `list_id` (sprint destino) — altera a list nativa; **obrigatorio** para workflow de status da sprint |
| Adicionar a outra list | `clickup_add_task_to_list` | `task_id`, `list_id` — **nao** substitui move; mantem home list e workflow original |
| Remover de list adicional | `clickup_remove_task_from_list` | `task_id`, `list_id` — pre-requisito do move quando a sprint ja figura em `locations` |

## Home list, workflow de status e promocao para Sprint

### Regra: home list define os status

No Squad Revenue, **Backlog Revenue** e as lists de **Sprint** (pasta `Sprints 20XX`) usam workflows de status **diferentes**. A **home list** (`task.list` na API) determina quais status a task aceita. O array `locations` (lists adicionais via ClickApp Tasks in Multiple Lists) **nao** troca o workflow.

| List | Pasta tipica | Status tipicos |
|---|---|---|
| **Backlog Revenue** (`901304510034`) | Backlog | `to do`, `refinamento técnico`, `épico`, `débito técnico`, ... |
| **Sprint N (M/D - M/D)** | Sprints 20XX | `to do`, `em andamento`, `blocked`, `complete` |

**Diagnostico via API** (`clickup_get_task`, `detail_level: detailed`):

| Situacao | `list` | `locations` | Prefixo do status ID |
|---|---|---|---|
| Nativa na sprint (correto) | Sprint 12 | `[]` | `p55140870_*` (space Squad Revenue) |
| Home no Backlog + sprint adicional (incorreto para board) | Backlog Revenue | `[{ Sprint 12 }]` | `sc901304510034_*` (list Backlog) |

**Sintomas de home list errada na sprint:** a US aparece no board, mas o dropdown de status mostra opcoes do Backlog; `clickup_update_task` com `status: em andamento` falha com `Status does not exist`; colunas do board (`em andamento`, `blocked`) nao recebem a task.

### Cadastro novo (preferencial)

Nas etapas 7.1 e 7.2, o `list_id` em `clickup_create_task` **deve ser sempre** o da sprint corrente (etapa 3). **Nunca** cadastrar US ou TF no Backlog Revenue quando o destino operacional e a sprint em curso.

### Promover US/TF existentes do Backlog para a sprint

Quando o utilizador pedir para mover historias **sem recriar** (preservar IDs, descricoes, subtasks e links):

1. Obter `list_id` da sprint corrente (etapa 3).
2. Por task: `clickup_get_task` e inspecionar `list` e `locations`.
3. Se `locations` ja contiver a sprint alvo, chamar **`clickup_remove_task_from_list`** (`task_id`, `list_id` da sprint) **antes** do move. Sem este passo, `clickup_move_task` tende a falhar com **400**.
4. Chamar **`clickup_move_task`** (`task_id`, `list_id` da sprint) para alterar a home list.
5. **Nao usar** `clickup_add_task_to_list` quando o objetivo e workflow nativo da sprint: essa operacao apenas adiciona visibilidade no board, mantendo status do Backlog.
6. **Validar** apos o move:
   - `list.id` = sprint; `locations` = `[]` (ou sem a sprint como adicional)
   - `clickup_update_task` com um status da sprint (ex.: `em andamento`) deve suceder
   - Reverter status de teste para `to do` se a mudanca foi apenas de validacao
7. Subtasks da US **acompanham** o move da pai (home list das TFs passa a ser a sprint).

**Nao recriar** tasks nem alterar `markdown_description`/conteudo, salvo pedido explicito do utilizador.

```dot
digraph promote_sprint {
    rankdir=TB;
    node [shape=box];

    start [label="US no Backlog;\nutilizador pede mover para sprint"];
    check_loc [label="locations contem\nsprint alvo?" shape=diamond];
    remove [label="clickup_remove_task_from_list\n(task, sprint_list_id)"];
    move [label="clickup_move_task\n(task, sprint_list_id)"];
    verify [label="Validar list + status\nem andamento aceito"];
    done [label="US nativa na sprint"];

    start -> check_loc;
    check_loc -> remove [label="sim"];
    check_loc -> move [label="nao"];
    remove -> move;
    move -> verify;
    verify -> done;
}
```

## Fluxo de Execucao

```dot
digraph sync {
    rankdir=TB;
    node [shape=box];

    trigger [label="Utilizador aciona comando\ncom referencia ao backlog SDD" shape=ellipse];
    read [label="1. Ler e Parsear\ntasks.md ou single-tasks.md"];
    epic [label="2. Resolver Epico"];
    sprint [label="3. Detectar Sprint Atual"];
    dedup [label="4. Identificar Novos vs Existentes"];
    loop [label="5. Para cada User Story..." shape=diamond];
    present [label="6. Apresentar resumo da US"];
    mode [label="Fonte satisfaz criterio\nSDD aprovado?" shape=diamond];
    confirm [label="AskUserQuestion:\nCadastrar / Alterar / Pular?" shape=diamond];
    create [label="7. Criar US + Tarefas no ClickUp"];
    update_doc [label="8. Atualizar artefato com links"];
    alter [label="Utilizador ajusta, reapresentar"];
    skip [label="Pular para proxima US"];
    report [label="9. Relatorio Final"];

    trigger -> read;
    read -> epic;
    epic -> sprint;
    sprint -> dedup;
    dedup -> loop;
    loop -> present [label="proxima US nova"];
    present -> mode;
    mode -> create [label="sim — sem AskUserQuestion\npor US (backlog SDD)"];
    mode -> confirm [label="nao — confirmar\nantes de cadastrar"];
    confirm -> create [label="Cadastrar"];
    confirm -> alter [label="Alterar"];
    confirm -> skip [label="Pular"];
    create -> update_doc;
    alter -> present;
    update_doc -> loop;
    skip -> loop;
    loop -> report [label="todas processadas"];
}
```

## Etapas Detalhadas

### 1. Ler e Parsear tasks.md ou single-tasks.md

Leia o `tasks.md` **ou** o `single-tasks.md` da pasta indicada (mesmo formato de User Stories e Tarefas) e extraia:

**Validacao obrigatoria para `single-tasks.md`:** contar Tarefas (`#### TF-`). Se **> 5**, **interromper** a integracao, informar o utilizador e exigir fluxo completo (`spec.md` + `plan.md` + `tasks.md`).

**Epico de Referencia:**
- Campo `**Epico:**` no cabecalho — extrair nome e, se presente, link ClickUp

**User Stories:**
- Cada bloco iniciado por `## US-XX:` ou `## [US-XX]:`
- Extrair: titulo, narrativa de valor, criterios de aceitacao, **story points** (campo obrigatorio para mapeamento ao custom field "Pontos sprint"), prioridade, sistema
- Detectar se ja possui campo `**ClickUp:**` com link (item existente)

**Fallback de Story Points (ausente ou fora da tabela de UUIDs):** se uma US **nao** tiver story points no artefato, ou o valor **nao** constar da tabela de UUIDs (etapa 7.1 — valores validos: 1, 2, 3, 5, 8, 13, 15, 20, 25, 28), **interromper antes de cadastrar essa US** e perguntar ao utilizador: corrigir o artefato com um valor valido, ou cadastrar a US **sem** o campo "Pontos sprint". Se o utilizador optar por cadastrar sem o campo, omitir `custom_fields` na criacao e **sinalizar no relatorio final** (coluna/linha de observacao "Story Points ausente"). Nunca inventar nem arredondar story points.

**Tarefas (por User Story):**
- Cada bloco iniciado por `#### TF-XX-YY:` dentro de uma US
- Extrair: titulo, descricao/objetivo, especificacao tecnica resumida, testes de aceitacao
- Detectar se ja possui campo `**ClickUp:**` com link (item existente)

Montar inventario:

```markdown
## Inventario Parseado

| Item | Tipo | Story Points | Status | task_id ClickUp | parent (US) | Link ClickUp |
|---|---|---|---|---|---|---|
| US-01: Nome | User Story | 3 | Novo | — | — | — |
| TF-01-01: Nome | Tarefa (US-01) | — | Novo | — | — | — |
| TF-01-02: Nome | Tarefa (US-01) | — | Novo | — | — | — |
| US-02: Nome | User Story | 5 | Existente | 86abc123 | — | https://app.clickup.com/t/XXXXX |
```

#### Contrato de persistencia de estado de runtime

Este inventario e a **fonte unica do estado de runtime** entre etapas e iteracoes. Persisti-lo via **TodoWrite** (ou mantendo a tabela acima atualizada incrementalmente no contexto da sessao) e atualiza-lo a cada operacao no ClickUp. Os identificadores abaixo **devem** ser recuperados deste inventario — nunca reconstruidos por inferencia:

| Identificador | Origem | Onde persistir e recuperar |
|---|---|---|
| `list_id` da sprint corrente | Etapa 3 | Registrar em uma linha de cabecalho do inventario (ex.: `**Sprint list_id:** 901325973338`) logo apos a etapa 3; recuperar dali em **todas** as criacoes (7.1, 7.2) |
| `task_id` do Epico | Etapa 2 | Registrar como `**Epico task_id:** XXXXX` no cabecalho do inventario; recuperar na vinculacao via `clickup_add_task_link` (7.1) |
| `task_id` da US criada | Etapa 7.1 | Gravar na coluna `task_id ClickUp` da linha da US **imediatamente** apos a criacao; recuperar como `parent` ao criar suas Tarefas (7.2) |
| `parent` de cada Tarefa | Etapa 7.1 (= `task_id` da US) | Coluna `parent (US)` da linha da Tarefa |

Antes de qualquer `clickup_create_task`, **ler o valor do inventario**; se o identificador requerido (`list_id`, `parent`, `task_id` do Epico) estiver vazio, **interromper** a etapa e resolver a dependencia (re-executar a etapa que o produz) antes de prosseguir — nunca cadastrar com identificador ausente ou presumido.

### 2. Resolver Epico

**Se o utilizador forneceu link do Epico:**
- Extrair `task_id` do link (pattern `https://app.clickup.com/t/XXXXX`)
- Chamar `clickup_get_task` com `task_id` para validar que existe e obter dados (nome, custom fields)
- Guardar `task_id` do Epico para vinculacao via `clickup_add_task_link`

**Se o artefato (`tasks.md` / `single-tasks.md`) tem referencia ao Epico mas sem link:**
- Solicitar ao utilizador o link do Epico no ClickUp
- Validar com `clickup_get_task`

**Se nenhuma referencia ao Epico:**
- Perguntar ao utilizador: "Qual e o link do Epico no ClickUp para vincular as User Stories?"

**Vinculacao ao Epico:** Usar `clickup_add_task_link` (linked tasks) — **NAO** usar o custom field "Vinculo". O linked task cria uma relacao bidirecional visivel na UI do ClickUp entre a User Story e o Epico. Chamar `clickup_add_task_link` com `task_id` da User Story e `links_to` do Epico apos a criacao de cada User Story.

### 3. Detectar Sprint Atual (List ID)

1. **Obrigatorio:** Sempre recuperar a sprint corrente em **Squad Revenue**. Chamar `clickup_get_workspace_hierarchy` com **team_id** `30983694` e **folder_id** (Squad Revenue) `55140870` (ou space_ids correspondentes), `max_depth: 2`, e localizar no folder Squad Revenue a List que corresponde à sprint atual (ex.: nome contendo "Sprint" e datas que englobem a data de hoje — pattern "Sprint X (M/D - M/D)").
2. **Fuso horario:** a data de hoje usada para o match de sprint e a data corrente no fuso **America/Sao_Paulo** (UTC-03:00). Converter qualquer comparacao de datas para esse fuso antes de avaliar se a sprint engloba "hoje".
3. **Gap ou sobreposicao de sprints:** se a data de hoje **nao cair dentro de nenhuma** sprint (gap entre sprints) ou cair dentro de **mais de uma** (sobreposicao), **nao inferir** qual usar — apresentar ao utilizador as sprints candidatas (nome e intervalo de datas) e **perguntar qual usar** antes de prosseguir.
4. Se a sprint correta **nao for localizada**: **informar ao utilizador** (ex.: "Nao foi possivel localizar a sprint corrente em Squad Revenue. Verifique no ClickUp se a list da sprint existe e se o folder Squad Revenue esta acessivel.") e **interromper a integracao** — nao prosseguir com o cadastro de User Stories ou tarefas.
5. Se o utilizador tiver indicado outro espaco/sprint, buscar nesse contexto a List correspondente; se nao encontrar, igualmente informar e interromper.
6. Se existir mais do que uma list candidata (sprint corrente), apresentar opcoes ao utilizador para escolher.
7. Guardar o `list_id` obtido no cabecalho do inventario (ver **Contrato de persistencia de estado de runtime** na etapa 1) para uso em todas as criacoes.

### 4. Identificar Novos vs Existentes

Para cada item no inventario:

**Existente (tem link ClickUp no artefato fonte):**
- Marcar como `existente` — nao sera recriado
- Se o utilizador quiser atualizar, usara `clickup_update_task`

**Novo (sem link ClickUp):**
- Executar `clickup_search` com o nome exato da US para verificar se ja existe no workspace
- Se encontrar match, avisar o utilizador: "Encontrei uma US com nome similar no ClickUp: [link]. Deseja vincular a esta ou criar nova?"
- Se nao encontrar match, marcar como `novo`

### 5. Loop de User Stories

Processar cada User Story **sequencialmente**, na ordem do artefato fonte. Para cada US marcada como `nova`, executar o corpo do loop — **etapa 6** (apresentar resumo e decidir modo SDD vs interativo), **etapa 7** (criar US + Tarefas no ClickUp) e **etapa 8** (atualizar o artefato com os links) — e so entao avancar para a proxima US. US marcadas como `existente` sao ignoradas no loop (salvo pedido de atualizacao). Apos processar todas, seguir para a **etapa 9** (relatorio final).

### Comunicacao para Destinatarios (CNV)

As descricoes de User Stories e Tarefas cadastradas no ClickUp serao lidas por PMs, desenvolvedores e stakeholders — sao comunicacao direcionada a destinatarios. **OBRIGATORIO:** Ao compor `markdown_description` de qualquer item (US ou Tarefa), ler e seguir a skill /scrapforge:cnv. Aplicar CNV (padrao OSNP): tom factual, sem julgamentos, necessidades explicitas e pedidos claros quando aplicavel.

### 6. Apresentar ao Utilizador e Confirmacao (CRITICO)

Para cada User Story **nova**, apresentar o resumo formatado (independente do modo):

```markdown
---
## US-XX: [Nome da User Story]

**Story Points:** [X]
**Prioridade:** [P0/P1/P2]
**Sistema:** [repositorio]
**Tarefas:** [N] subtasks

**Narrativa:**
> Eu como [ator], eu quero [funcionalidade], para que [valor].

**Tarefas a cadastrar:**
1. TF-XX-01: [Nome]
2. TF-XX-02: [Nome]
3. TF-XX-03: [Nome]
---
```

**Modo backlog SDD (excecao):** quando a fonte satisfaz **todas** as condicoes de **Criterio observavel: fonte "SDD aprovado"** (`tasks.md` apos spec/plan, ou `single-tasks.md` <= 5 TF, com os marcadores do blueprint), **nao** e obrigatorio `AskUserQuestion` por User Story. Apos o resumo (pode ser breve ou em lote no relatorio intermedio), **cadastrar** a US e as suas Tarefas no ClickUp, salvo bloqueio objetivo (ex.: falha de Epico, sprint nao encontrada, duplicata nao resolvida, `single-tasks.md` com mais de 5 TF).

**Modo interativo (padrao quando a excecao nao se aplica):** quando a fonte **nao** satisfaz o **Criterio observavel: fonte "SDD aprovado"** (nome diverge, marcadores ausentes, rascunho manual, outro ficheiro) ou o utilizador pediu revisao passo a passo, perguntar ao utilizador usando `AskUserQuestion`:

| Opcao | Acao |
|---|---|
| **Cadastrar** | Cria a US e todas as suas Tarefas no ClickUp |
| **Alterar** | Utilizador informa o que quer mudar, ajustar e reapresentar |
| **Pular** | Nao cadastra essa US, segue para a proxima |

### 7. Criar no ClickUp

#### 7.1 Criar User Story

Chamar `clickup_create_task`:

```json
{
  "name": "US XX: [Titulo da User Story]",
  "list_id": "[list_id da Sprint]",
  "task_type": "User Story",
  "markdown_description": "[Narrativa + Contexto + Criterios de Aceitacao]",
  "priority": "[mapear P0->urgent, P1->high, P2->normal]",
  "custom_fields": [
    {
      "id": "5a42fa3b-3f55-4219-9f6b-25cd849de897",
      "value": "[UUID da opcao de Story Points — ver tabela abaixo]"
    }
  ]
}
```

Apos criacao bem-sucedida, vincular ao Epico via linked tasks:

```json
clickup_add_task_link({ "task_id": "[id da US criada]", "links_to": "[task_id do Epico]" })
```

**Mapeamento de Prioridade:**

| SDD | ClickUp |
|---|---|
| P0 | urgent |
| P1 | high |
| P2 | normal |

**Mapeamento de Story Points (campo "Pontos sprint"):**

O custom field `Pontos sprint` (`id: 5a42fa3b-3f55-4219-9f6b-25cd849de897`) e um dropdown. O `value` a enviar e o **UUID (`id`) da opcao**, nao o `orderindex`. A API do ClickUp exige o UUID da opcao para custom fields do tipo `drop_down`.

| Story Points | UUID da opcao (value) |
|---|---|
| 1 | `792178f3-4cb0-404c-a2b1-a65cdaed4f02` |
| 2 | `87b5f6b8-9909-4dfb-aab8-2101fea3121f` |
| 3 | `3736ace3-435d-47d8-a1b6-3c29e483e5f8` |
| 5 | `97fd7893-5f43-4eaa-a274-7af757efe17e` |
| 8 | `fd71cbc4-3806-4661-af69-746321fae0a0` |
| 13 | `915a6999-31f2-419e-9f3e-005d2c249912` |
| 15 | `02e80c87-6c5d-489e-9b2c-6dd9099de9a1` |
| 20 | `6af1176d-3899-42a2-a708-22cd2c9bf09f` |
| 25 | `78465f60-d693-4d96-ac73-8ad112f29433` |
| 28 | `893185a2-d86d-44b2-ac31-66a1ac059968` |

**IMPORTANTE:** Este campo deve ser preenchido **apenas para User Stories**, nunca para Tarefas (subtasks).

**Story points ausente ou fora da tabela:** se o valor da US nao constar das linhas acima (1, 2, 3, 5, 8, 13, 15, 20, 25, 28) ou estiver ausente, aplicar o **Fallback de Story Points** definido na etapa 1 — interromper e perguntar ao utilizador (corrigir o artefato ou cadastrar sem o campo, omitindo `custom_fields` e sinalizando no relatorio). Nunca mapear para o UUID mais proximo.

**IMPORTANTE (home list):** O `list_id` **deve ser o da sprint corrente** (etapa 3), nunca Backlog Revenue. Caso contrario, a US ficara com workflow de status do Backlog mesmo aparecendo no board da sprint. Ver secao **Home list, workflow de status e promocao para Sprint**.

**Composicao do `markdown_description` da User Story:**

```markdown
[Narrativa: Eu como... Eu quero... Para que...]

**Valor:** [Contexto de negocio]

### Criterios de Aceitacao
- [ ] [Criterio 1]
- [ ] [Criterio 2]
- [ ] [Criterio N]
```

**Nota PlantUML:** Se o texto da User Story contiver blocos ` ```plantuml ... ``` `, mante-los intactos no `markdown_description` na criacao inicial. Apos o upload do attachment (etapa 7.3), a descricao sera atualizada (etapa 7.4) para embutir a imagem renderizada e mover o codigo PlantUML para um bloco colapsavel.

Guardar o `id` e `url` retornados para a proxima etapa.

#### 7.2 Criar Tarefas (Subtasks)

Para cada Tarefa da User Story, chamar `clickup_create_task`:

```json
{
  "name": "[TF-XX-YY] [Titulo da Tarefa]",
  "list_id": "[list_id da Sprint]",
  "parent": "[task_id da User Story criada no passo 7.1]",
  "markdown_description": "[Descricao + Especificacao Tecnica + DoD]"
}
```

**IMPORTANTE:** Tarefas NAO recebem `task_type` nem o custom field "Pontos sprint". Story Points pertencem a User Story pai.

**IMPORTANTE (home list):** O `list_id` da US e de cada TF deve ser o da **sprint corrente**, nunca Backlog Revenue. Ver secao **Home list, workflow de status e promocao para Sprint**.

**Composicao do `markdown_description` da Tarefa:**

```markdown
**User Story:** [US-XX] [Nome da US]
**Sistema:** [repositorio]

### Descricao e Objetivo
> Eu como [ator], eu quero [acao tecnica], para que [contribuicao para valor da US].

*Contexto Arquitetural:* [contexto]

### Especificacao Tecnica
[Pontos de interceptacao, dados/persistencia, contratos resumidos]

### Orientacao de Execucao

**Contexto de Entrada — ler antes de implementar:**
1. `[ficheiro]` — [motivo]
2. `[ficheiro]` — [motivo]

**Passos de Implementacao:**
1. [Passo atomico]
2. [Passo atomico]

**Comando de Validacao:**
[comando de teste — ex: npm test -- --testPathPattern="[pattern]"]

**Restricoes:**
- NAO [restricao especifica da TF]

### Testes de Aceitacao (Definition of Done)
- [ ] [Criterio 1]
- [ ] [Criterio 2]
- [ ] [Criterio N]
```

**Nota:** Sub-secoes 4.5 (Skills Obrigatorias), 4.6 (Criterios de Saida) e 4.7 (Decomposicao Ralph) do template de Tarefa NAO sobem ao ClickUp — sao conceitos internos ao Scrapforge/Claude Code e ao saga.

**Nota PlantUML:** Mesma regra da etapa 7.1 — manter blocos PlantUML intactos no `markdown_description` na criacao inicial. A etapa 7.4 atualizara a descricao com a imagem embutida apos o upload.

Guardar o `id` e `url` de cada Tarefa criada.

#### 7.3 Processar Diagramas PlantUML

Apos criar a User Story (7.1) e suas Tarefas (7.2), processar diagramas PlantUML de todos os items recem-criados (a US e cada Tarefa).

**Verificacao inicial (uma unica vez no inicio do sync):**
Executar `plantuml -version` para confirmar que o CLI esta disponivel. Se falhar, avisar o utilizador e pular todo o processamento de diagramas para o restante da execucao.

**Para cada item recem-criado (US ou Tarefa) que possua blocos PlantUML no `markdown_description`:**

1. Extrair cada bloco ` ```plantuml ... ``` ` do conteudo original no artefato fonte (`tasks.md` ou `single-tasks.md`)
2. Criar o diretorio temporario (se ainda nao existir): `mkdir -p /tmp/expert-clickup/`
3. Salvar o conteudo do bloco (incluindo `@startuml`/`@enduml`) em `/tmp/expert-clickup/<ITEM_ID>-diagrama-<N>.puml`
   - `<ITEM_ID>` = identificador do item (ex: `US-01`, `TF-01-01`)
   - `<N>` = indice sequencial do bloco PlantUML no texto do item (comecando em 1)
4. Executar: `plantuml -t png /tmp/expert-clickup/<ITEM_ID>-diagrama-<N>.puml`
   - Isso gera `/tmp/expert-clickup/<ITEM_ID>-diagrama-<N>.png` no mesmo diretorio
5. Fazer upload do PNG para o ClickUp usando a estrategia de fallback descrita abaixo
6. Repetir passos 3-5 para cada bloco PlantUML do item
7. Se a geracao ou upload de um diagrama falhar, registrar o erro e continuar com o proximo

##### Estrategia de Upload com Fallback

**Tentativa 1 — file_data (base64 direto):**

Ler o PNG e converter para base64: `base64 -i /tmp/expert-clickup/<ITEM_ID>-diagrama-<N>.png | tr -d '\n'`

Chamar `clickup_attach_task_file`:
```json
{
  "task_id": "<id retornado na criacao do item>",
  "file_name": "<ITEM_ID>-diagrama-<N>.png",
  "file_data": "<base64 do PNG, sem prefixo data URL>"
}
```

Se concluir com sucesso, seguir para o proximo diagrama.

**Tentativa 2 (fallback) — file_url via devtunnel:**

Se a Tentativa 1 travar (timeout) ou falhar (erro de payload), usar `devtunnel` para servir o arquivo via URL temporaria:

1. **Iniciar servidor HTTP local** (uma unica vez por batch de uploads):
   ```bash
   python3 -m http.server 8899 --directory /tmp/expert-clickup/ &
   HTTP_PID=$!
   ```

2. **Criar tunnel** (requer variavel de ambiente para extracao do bundle .NET):
   ```bash
   DOTNET_BUNDLE_EXTRACT_BASE_DIR=/tmp/devtunnel-extract devtunnel host -p 8899 --allow-anonymous &
   TUNNEL_PID=$!
   ```
   Aguardar ate a URL publica aparecer no output do terminal (pattern: `https://<id>-8899.<region>.devtunnels.ms/`).
   Ler o output do terminal para capturar a URL (a linha contem `Connect via browser:`). **Timeout de captura: 30s** — se a URL nao aparecer nesse intervalo, encerrar `devtunnel` e o servidor HTTP, registrar o erro e aplicar a Graceful Degradation (manter o bloco PlantUML como texto na descricao).

3. **Compor URL do arquivo:** `<tunnel_url>/<ITEM_ID>-diagrama-<N>.png`

4. **Chamar `clickup_attach_task_file`** com `file_url`:
   ```json
   {
     "task_id": "<id>",
     "file_name": "<ITEM_ID>-diagrama-<N>.png",
     "file_url": "<tunnel_url>/<ITEM_ID>-diagrama-<N>.png"
   }
   ```

5. **Reutilizar** o mesmo tunnel para todos os diagramas pendentes do batch

6. **Encerrar obrigatoriamente** apos o ultimo upload:
   ```bash
   kill $TUNNEL_PID 2>/dev/null
   kill $HTTP_PID 2>/dev/null
   ```
   A URL publica para de funcionar instantaneamente — nenhum arquivo permanece exposto.

**Regras de seguranca do devtunnel:**
- O tunnel deve existir **apenas pelo tempo minimo necessario** para o(s) upload(s)
- Se houver multiplos diagramas, reutilizar o mesmo tunnel para todos antes de encerrar
- Sempre encerrar tunnel e servidor HTTP ao final, mesmo em caso de erro (usar try/finally ou equivalente)
- O diretorio servido deve ser `/tmp/expert-clickup/` (contendo apenas arquivos temporarios da sincronizacao)
- Se `devtunnel` nao estiver disponivel e `file_data` falhar, registrar o erro e continuar

**Limpeza de temporarios:**
- Apos todos os items de uma User Story: `rm -f /tmp/expert-clickup/<ITEM_ID>-diagrama-*`
- Apos todo o processo de sync: `rm -rf /tmp/expert-clickup/`

##### Graceful Degradation

- Se o comando `plantuml` nao estiver disponivel no sistema, **avisar o utilizador** e continuar o cadastro normalmente (sem imagens) — o cadastro da task nunca deve falhar por causa de diagramas
- Se a geracao de um diagrama especifico falhar (erro de sintaxe PlantUML, por exemplo), registrar o erro e continuar com os proximos diagramas
- Se o `devtunnel` nao estiver disponivel e o `file_data` falhar, registrar o erro e continuar — o diagrama PlantUML permanece como texto no `markdown_description`

#### 7.4 Embutir Diagramas na Descricao (pos-upload)

Apos o upload bem-sucedido de cada diagrama (etapa 7.3), a descricao da task deve ser atualizada para exibir a imagem renderizada inline. Cada diagrama deve ter **titulo em negrito** e **descricao do que representa** acima da imagem, para que qualquer leitor entenda o contexto sem precisar abrir o attachment.

**Para cada item que teve diagramas anexados com sucesso:**

1. **Obter a URL do attachment:** Chamar `clickup_get_task` com `task_id` e `detail_level: "detailed"` para obter o array `attachments`. Localizar o attachment pelo `title` (ex: `TF-03-04-diagrama-1.png`) e extrair o campo `url` (pattern: `https://t<workspace>.p.clickup-attachments.com/...`).

2. **Recompor a descricao:** Se o diagrama veio de um bloco PlantUML no texto, substituir o bloco. Se o diagrama foi gerado externamente e anexado via upload, adicionar uma secao "Diagramas de Arquitetura" na descricao. Em ambos os casos, usar o formato:

```markdown
**[Titulo do Diagrama — ex: C4 Nivel 2, Diagrama de Sequencia]**
[1-2 frases descrevendo o que o diagrama mostra e por que e relevante para esta historia/tarefa.]

![<nome-do-diagrama>.png](<attachment_url>)
```

Se o diagrama veio de um bloco PlantUML, preservar o codigo-fonte em bloco colapsavel:

```markdown
**[Titulo do Diagrama]**
[Descricao do que o diagrama mostra.]

![<nome-do-diagrama>.png](<attachment_url>)

<details>
<summary>Codigo PlantUML (fonte do diagrama)</summary>

` `` 
<conteudo original do bloco @startuml ... @enduml>
` ``
</details>
```

3. **Agrupar diagramas:** Se a task tem multiplos diagramas, agrupar todos sob um heading `### Diagramas de Arquitetura` na descricao, antes dos criterios de aceitacao.

4. **Atualizar a task:** Chamar `clickup_update_task` com `task_id` e `markdown_description` contendo a descricao recomposta.

**Regras:**
- Cada diagrama embutido DEVE ter titulo em negrito e descricao contextual — nunca inserir imagem sozinha sem explicacao
- Substituir **apenas** blocos PlantUML cujo diagrama foi anexado com sucesso
- Se o upload de um diagrama falhou, manter o bloco PlantUML cru intacto na descricao (sem `<details>`)
- Se a task nao possui nenhum bloco PlantUML, pular esta etapa
- Se o `clickup_get_task` nao retornar attachments (ex: upload falhou silenciosamente), manter a descricao original

### 8. Atualizar tasks.md ou single-tasks.md

Apos cada User Story cadastrada com sucesso (US + suas Tarefas), no **mesmo ficheiro** que serviu de fonte:

**No cabecalho da User Story**, adicionar apos a linha de `**Prioridade:**`:

```markdown
**ClickUp:** [US-XX](https://app.clickup.com/t/XXXXX)
```

**No cabecalho de cada Tarefa**, adicionar apos a linha de `**Prioridade:**`:

```markdown
**ClickUp:** [TF-XX-YY](https://app.clickup.com/t/XXXXX)
```

Usar `StrReplace` para inserir as linhas no local correto do `tasks.md` ou `single-tasks.md`.

### 9. Relatorio Final

Ao finalizar todas as User Stories, apresentar relatorio:

```markdown
# Relatorio de Sincronizacao ClickUp

**Epico:** [E-XX] [Nome] — [link]
**Sprint:** [Nome da Sprint] — List ID: [id]

## Items Criados

| Item | Tipo | Link ClickUp |
|---|---|---|
| US-01: Nome | User Story | [link] |
| TF-01-01: Nome | Tarefa | [link] |
| TF-01-02: Nome | Tarefa | [link] |

## Items Pulados

| Item | Motivo |
|---|---|
| US-02: Nome | Pulado pelo utilizador |

## Items Existentes (nao alterados)

| Item | Link ClickUp |
|---|---|
| US-03: Nome | [link] |

## Diagramas Anexados

| Item | Diagrama | Upload | Embed |
|---|---|---|---|
| US-01 | US-01-diagrama-1.png | Anexado | Embutido na descricao |
| TF-01-01 | TF-01-01-diagrama-1.png | Anexado | Embutido na descricao |
| TF-01-02 | — | Sem diagramas | — |

## Erros

| Item | Erro |
|---|---|
| [se houver] | [descricao do erro] |
```

**Retorno machine-readable (para chamadoras/orquestradores):** alem do relatorio em markdown, emitir um bloco JSON final com o resultado estruturado:

```json
{
  "sprint": { "name": "Sprint X (M/D - M/D)", "list_id": "..." },
  "epic": { "task_id": "...", "url": "..." },
  "created": [{ "ref": "US-01", "type": "User Story", "task_id": "...", "url": "...", "story_points_omitted": false }],
  "skipped": [{ "ref": "US-02", "reason": "..." }],
  "existing": [{ "ref": "US-03", "url": "..." }],
  "errors": [{ "ref": "...", "error": "..." }]
}
```

## Custom Fields de User Stories

Ao criar User Stories no ClickUp, alem dos campos padrao (`name`, `list_id`, `task_type`, `priority`, `markdown_description`), preencha os custom fields obrigatorios via `custom_fields` no payload de `clickup_create_task`.

| Campo | ID | Tipo | Quando usar |
|---|---|---|---|
| **Pontos sprint** | `5a42fa3b-3f55-4219-9f6b-25cd849de897` | `drop_down` | **Somente User Stories** — valor e o **UUID da opcao** (ex: 3 pontos = `value: "3736ace3-435d-47d8-a1b6-3c29e483e5f8"`) |

**Vinculacao ao Epico:** Usar `clickup_add_task_link` (linked tasks bidirecional) apos a criacao da User Story. **NAO** usar o custom field "Vinculo" (`3aaeae67-cde8-456c-a59d-3dd1de7cddde`) — ele pode nao estar disponivel em todas as lists (ex: Sprints vs Backlog).

**Tarefas (subtasks) NAO devem receber o campo "Pontos sprint".** Story Points pertencem a User Story, nunca as Tarefas individuais.

## Checklist de Execucao

Crie via TodoWrite ao iniciar o comando:

- [ ] Ler e parsear `tasks.md` ou `single-tasks.md`; se `single-tasks.md`, validar **<= 5 TF** antes de prosseguir
- [ ] Obter/validar referencia do Epico
- [ ] Detectar Sprint atual (List ID)
- [ ] Confirmar que cadastro novo usa `list_id` da sprint (nao Backlog Revenue)
- [ ] Se promover US existente do Backlog: `remove_task_from_list` (se em `locations`) + `move_task` + validar status da sprint
- [ ] Identificar items novos vs existentes
- [ ] Para cada US: apresentar resumo; se modo SDD (`tasks.md` / `single-tasks.md`), cadastrar sem AskUserQuestion por US; caso contrario, confirmar e cadastrar
- [ ] Para cada Tarefa da US: cadastrar como subtask
- [ ] Para cada item com PlantUML: gerar PNG, anexar no ClickUp, embutir na descricao, limpar temporarios
- [ ] Atualizar artefato fonte com links ClickUp
- [ ] Relatorio final: items criados, pulados, erros

## Restricoes (Inegociaveis)

- **NUNCA** crie items no ClickUp sem confirmacao explicita do utilizador **para cada User Story**, **exceto** quando o cadastro for feito a partir de **`tasks.md`** (fluxo completo SDD aprovado) ou **`single-tasks.md`** (fluxo incremental, **ate 5 TF**, aprovado), ambos no padrao **/scrapforge:scrapforge-blueprint**. Nessa excecao, o cadastro pode prosseguir **sem** `AskUserQuestion` por US, mantendo as demais salvaguardas (Epico, sprint, deduplicacao, falhas de API, limite de TF no incremental).
- **NUNCA** duplique items — sempre verificar links existentes no artefato fonte e buscar no ClickUp antes de criar
- **NUNCA** crie Epicos — eles sao responsabilidade do time de PM
- **NUNCA** cadastre Tarefas sem antes ter a User Story pai criada com sucesso
- **NUNCA** cadastre US/TF no Backlog Revenue quando o destino operacional e a sprint corrente — usar `list_id` da sprint em `clickup_create_task`
- **NUNCA** use `clickup_add_task_to_list` como substituto de promover para sprint quando o objetivo e workflow de status da sprint (`to do` / `em andamento` / `blocked` / `complete`)
- **SEMPRE** que `clickup_move_task` falhar com 400 e a task ja estiver na sprint em `locations`, executar `clickup_remove_task_from_list` antes de repetir o move
- **NUNCA** use chamadas HTTP diretas — sempre use MCP `mcp-clickup` via tools MCP
- Se o cadastro de uma US falhar, **nao tente** cadastrar suas Tarefas — registre o erro e siga para a proxima US
- Se o cadastro de uma Tarefa falhar, registre o erro e continue com as proximas Tarefas da mesma US
- O `tasks.md` / `single-tasks.md` so deve ser editado **apos** cadastro bem-sucedido no ClickUp (insercao dos links). A "confirmacao" de conteudo e a **aprovacao previa do artefato** (`tasks.md` pos Fase 3 completa, ou `single-tasks.md` incremental), nao um passo extra por US no ClickUp.
- Se o comando `plantuml` nao estiver disponivel (erro ao executar `plantuml -version`), **avisar o utilizador** e continuar o cadastro sem gerar imagens
- Se a geracao de um diagrama especifico falhar, registrar o erro e continuar com os proximos diagramas
- Arquivos temporarios (`.puml` e `.png` em `/tmp/expert-clickup/`) devem ser **SEMPRE** excluidos ao final do processo, mesmo em caso de erro
- Sempre encerrar tunnel e servidor HTTP ao final, mesmo em caso de erro
- Sempre usar MCP `mcp-clickup` via tools MCP, nunca chamadas HTTP diretas
