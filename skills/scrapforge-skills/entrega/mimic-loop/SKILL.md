---
name: mimic-loop
description: Orquestracao iterativa com contexto limpo por iteracao, estado canonico no mcp-saga, sinais COMPLETE/ROTATE/GUTTER/DEFER, guardrails acumulativos, scripts bash utilitarios e fallback .mimic/. Use para processos longos, multi-TF com subagents, ou quando scrapforge-forge / TDAD delegam iteracoes.
metadata:
  obsidian_identifier: scrapforge:mimic-loop
---

# mimic-loop

Orquestra processos longos no padrao **controlador + subagent**: despacha cada iteracao via Agent tool a partir da sessao principal (controlador); inicia cada iteracao com contexto limpo lendo o estado persistido no **saga MCP** (`mcp-saga`). Delega operacoes deterministicas (parse, backoff, validacao, gutter) aos **scripts** em `scripts/` — este SKILL descreve *quando* invocar, nao implementa shell.

**Pre-requisitos:** `mcp-saga` disponivel no Claude Code (preferencial); `jq` no PATH para scripts; git no repo de trabalho para `mimic-gutter.sh`.

## 1. Identidade e gatilho

| Aspecto | Detalhe |
|---------|---------|
| Nome da skill | `mimic-loop` |
| Gatilhos | Invocacao explicita; encadeamento por /scrapforge:scrapforge-forge (TFs/US); escalacao documentada em TDAD |
| Artefactos | [`SKILL.md`](SKILL.md), [`reference.md`](reference.md), `templates/*`, `scripts/mimic-*.sh` |
| Leitura obrigatoria | [`reference.md`](reference.md) (schemas); templates antes de montar prompts |

## 2. Glossario

| Termo | Significado |
|-------|-------------|
| Iteracao | Um ciclo completo: montar contexto → subagent (Agent tool) → validar → inferir sinal → metricas |
| Controlador | Sessão principal do Claude Code que orquestra; nao executa TF de codigo |
| Subagent | Agent tool com contexto limpo; executa trabalho e regista saga |
| Sinal | COMPLETE, ROTATE, GUTTER, DEFER — decisao pos-iteracao |
| Guardrail | Instrucao acumulativa (note) injetada em iteracoes futuras |
| Handoff | Note `context` com factos para a proxima iteracao (handoff factual) |
| Gutter | Estagnacao/thrashing — mesmo problema sem progresso |
| Task group | Grupo numerico para paralelismo ordenado entre grupos |

## 3. Processo do controlador

1. **Inicializar** — `mimic-init.sh <workspace> [--project ...] [--task-file ...]` cria `.mimic/`, projecto saga (ou fallback), 3 guardrails iniciais.
2. **Sincronizar tasks** — `mimic-tasks.sh parse <tasks.md> --json --cache` quando aplicavel; criar/atualizar tasks no saga via tools MCP (nao duplicar logica de negocio nos scripts para criacao remota).
3. **Loop** ate `max_iterations` ou COMPLETE:
   - Ler estado: notes (guardrails, blockers, context, metrics), `task_list`.
   - Montar objeto de contexto conforme [`reference.md`](reference.md) (secao "Bloco de contexto JSON injectado no subagent").
   - Preencher `templates/prompt-iteration.md` (sequencial) ou `templates/prompt-parallel.md` (paralelo) substituindo `{CONTEXT_JSON}`, `{TASK_FILE}`, `{SKILL_REFS}`. O `parallel_restrictions` viaja **dentro** do `{CONTEXT_JSON}` (campo do bloco de contexto em [`reference.md`](reference.md)), nunca como placeholder separado.
   - Despachar subagent com o modelo resolvido pela secao 3.3 (modelo da task foco da iteracao; sem modelo declarado → herdado).
   - Pos-iteracao: validar o **objeto de retorno do subagent** (secao 3.1) e os JSONs gravados no saga com `mimic-validate.sh`; rodar `mimic-gutter.sh check <ws> --json`; **derivar o sinal efetivo** conforme a regra de precedencia (secao 3.2).
   - Se DEFER: `mimic-retry.sh calc-delay` + aguardar; re-tentar a mesma iteracao sem incrementar o contador de falhas consecutivas (erro transitorio). Se o DEFER esgotar `max_retries` sem sucesso, converter em GUTTER (falha real, +1) — ver secao 4.
   - Se GUTTER: incrementar o contador de falhas consecutivas; a 3 falhas reais → escalacao humana (secao 11).
   - `mimic-metrics.sh` para registar tendencia; opcionalmente `mimic-mirror.sh` para espelho human-readable.
4. **Encerrar** — resumo ao utilizador; PR apenas se parametro/processos o pedirem (/scrapforge:expert-pull-request).

Comportamentos de borda do controlador:

- **Input ausente** (sem `workspace`, sem `task-file` e sem tasks no saga): nao despachar iteracao; perguntar ao utilizador o escopo (tasks a executar) antes de iniciar o loop.
- **`max_iterations` atingido sem COMPLETE**: parar o loop, marcar o resultado como `incomplete` no resumo, listar tasks pendentes e ultimos sinais; tratar como encerramento controlado (nao e GUTTER nem escalacao por falha).

Em caso de ambiguidade com este resumo, prevalece o fluxo logico do diagrama PlantUML do SDD da feature em execucao (artefacto `plan.md` em `docs/specs/<feature>/plan.md` quando existir; na ausencia, este SKILL.md e a fonte).

### 3.0 Limites de autonomia destrutiva

Operacoes destrutivas sao **exclusivas do controlador** e nunca delegadas ao subagent de iteracao:

- `mimic-init.sh --clean-saga`, `--force` e qualquer `mimic-sync.sh clear` — apaga notes/snapshot; so o controlador, fora do loop (ex.: smoke test).
- `git reset --hard`, force-push, delete de branch/worktree — fora do escopo do subagent; o controlador decide, com confirmacao do utilizador.
- `git push` — o subagent push apenas se o controlador/utilizador o solicitar explicitamente (ver `templates/prompt-iteration.md`); por padrao apenas commita localmente.

### 3.1 Contrato de saida do subagent

Cada iteracao retorna ao controlador, **na resposta final do Agent tool**, um objeto JSON com este schema (espelhado em [`reference.md`](reference.md), secao "Retorno da iteracao"):

| Campo | Obrigatorio | Tipo |
|-------|-------------|------|
| `signal` | sim | `COMPLETE` \| `ROTATE` \| `GUTTER` \| `DEFER` |
| `evidence` | sim | string — facto observavel que justifica o sinal |
| `tasks_done` | sim | array de string (ids de tasks concluidas nesta iteracao; vazio se nenhuma) |
| `next_action` | sim | string — proxima acao factual (ou `"none"` se COMPLETE) |
| `defer_reason` | nao | string — preencher apenas quando `signal = DEFER` |

O subagent grava o mesmo conteudo como note `signal` no saga (ver `reference.md`); a resposta final e a copia que o controlador consome diretamente.

### 3.2 Precedencia entre sinal auto-reportado e inferido

O controlador dispoe de duas fontes para o sinal: o `signal` **auto-reportado** pelo subagent (secao 3.1) e o sinal **inferido pelos scripts** (`mimic-gutter.sh`, `mimic-validate.sh`, estado do `task_list`). Regra de desempate, em ordem:

1. **GUTTER inferido vence.** Se `mimic-gutter.sh` reporta GUTTER (thrashing git, blocker repetido, validate falha persistente), o sinal efetivo e GUTTER — mesmo que o subagent tenha reportado COMPLETE ou ROTATE. O subagent pode nao perceber a propria estagnacao.
2. **Caso contrario, o sinal auto-reportado vence**, desde que validado: COMPLETE so e aceito se o `task_list` confirma todas as tasks `done`; se o subagent reporta COMPLETE mas ha tasks pendentes, rebaixar para ROTATE e registrar a divergencia como note `blocker`.
3. **DEFER** so e aceito como auto-reportado quando o motivo casa `mimic-retry.sh is-retryable`; caso contrario tratar como GUTTER (falha nao-transitoria mascarada de DEFER).

### 3.3 Selecao de modelo por task

Cada task pode declarar o modelo sugerido para o subagent que a executa. Valores aceitos: `haiku`, `sonnet`, `opus`, `fable` (enum do parametro `model` do Agent tool).

**Onde declarar** (ver `templates/task-template.md`):

| Nivel | Forma | Exemplo |
|-------|-------|---------|
| Subtask (checkbox) | Tag inline `[model: <valor>]` na linha | `- [ ] ST-01: Ajustar DTO [model: haiku]` |
| TF (metadados SDD) | Linha `**Modelo sugerido:** <valor>` | `- **Modelo sugerido:** sonnet` |

**Resolucao (ordem de precedencia):**

1. Tag da subtask (`model` no JSON de `mimic-tasks.sh parse/list/next`).
2. `**Modelo sugerido:**` da TF.
3. Nenhum declarado → **omitir** o parametro `model` no Agent tool; o subagent herda o modelo da sessao.

**Regras:**

- **Sequencial:** o modelo da iteracao e o da task foco (`mimic-tasks.sh next`). A iteracao executa apenas tasks com o mesmo modelo resolvido da task foco; ao encontrar task com modelo diferente, encerra com ROTATE para que a proxima iteracao seja despachada com o modelo correto.
- **Paralelo:** cada subagent recebe o modelo resolvido da sua propria task.
- **Valor invalido:** `mimic-tasks.sh` emite `[WARN]` em stderr e devolve `model: null`; o controlador usa o herdado e regista note `blocker` com a linha afetada (nao interrompe o loop).
- **Rastreio:** o modelo efetivo (`haiku` | `sonnet` | `opus` | `fable` | `inherited`) entra no campo `model` do bloco de contexto e na note `metrics` da iteracao.
- O controlador nao altera o modelo declarado por iniciativa propria (ex.: trocar `haiku` por `opus` apos GUTTER); essa mudanca e decisao do utilizador, apresentada na escalacao (secao 11).

## 4. Sistema de sinais

| Sinal | Evidencia tipica | Accao do controlador | Contador de falhas consecutivas |
|-------|------------------|----------------------|----------------------------------|
| **COMPLETE** | Todas as tasks `done` (confirmado pelo `task_list`) | Terminar loop | **reseta para 0** |
| **ROTATE** | Tasks pendentes, sem gutter, sem defer | Proxima iteracao | **reseta para 0** (houve progresso) |
| **GUTTER** | Thrashing git, mesmo blocker repetido, validate falha persistente | Incrementar; 3 consecutivas → escalar (secao 11) | **+1 (falha real)** |
| **DEFER** | Timeout, 429, 5xx, mensagem retryable (`mimic-retry.sh is-retryable`) | Backoff; re-tentar a mesma iteracao | **inalterado** (transitorio) |

**Falha real vs transitoria — regra operavel:**

- **Transitoria (DEFER):** erro retryable confirmado por `mimic-retry.sh is-retryable`. Nao conta como falha. Re-tentar com backoff ate `max_retries`.
- **Falha real (GUTTER, +1):** estagnacao sem progresso, ou um **DEFER que esgota `max_retries`** sem sucesso — neste ponto o transitorio vira falha real e incrementa o contador (+1 GUTTER).
- Uma iteracao **ROTATE ou COMPLETE reseta o contador consecutivo para 0**: houve progresso, a sequencia de falhas foi quebrada. O contador so dispara escalacao quando atinge 3 **sem** interrupcao por ROTATE/COMPLETE.

## 5. Modos de operacao

| Modo | Descricao |
|------|-----------|
| **loop** | Default — N iteracoes ate COMPLETE ou limite |
| **single-iteration** (smoke test) | Uma iteracao apenas para validar configuracao antes do loop longo |
| **parallel** | Tasks do mesmo grupo em paralelo (worktrees/branches separados); grupos em ordem crescente; usar `prompt-parallel.md` |

## 6. Integracao com Saga

- **Projecto:** `exec:{repo}:{scope}` (alinhado a /scrapforge:saga-session e /scrapforge:scrapforge-forge).
- **Notes:** tipos/tags descritos em [`reference.md`](reference.md) (guardrail, metrics, metrics_summary, signal, context, blocker, progress).
- **Tasks / comments:** breadcrumbs e estado de TF; ver skill /scrapforge:saga-session para tools.
- **Regra:** saga e fonte da verdade; ficheiros `.mimic/` sao cache/espelho/fallback.
- **Comunicação:** Aplicar /scrapforge:cnv ao redigir sinais, guardrails e sumários ao utilizador — tom direto, factual, sem ambiguidade.

## 7. Integracao com scripts

Todos em `skills/entrega/mimic-loop/scripts/`. Invocar via Shell com `MIMIC_WORKSPACE` apontando para o repo.

| Script | Subcomandos / uso | I/O |
|--------|-------------------|-----|
| `mimic-saga.sh` | `note-list`, `note-save`, `task-list`, `task-create`, `task-update`, `subtask-create`, `comment-add`, `comment-list`, `import-notes`, `clear-notes`, `project-create`, `project-find`, `health` | JSON com `--json` onde aplicavel; stderr `[FALLBACK]` em store local |
| `mimic-sync.sh` | `pull`, `clear`, `status` — bridge MCP→local-saga | `pull` le JSON stdin (saida de `note_list` MCP); `clear` remove notes; `status` mostra contagem |
| `mimic-init.sh` | `<workspace> [--project] [--task-file] [--force] [--clean-saga]` | Texto `[INIT]` |
| `mimic-tasks.sh` | `parse`, `list`, `next`, `count`, `complete`, `groups` | JSON ou texto |
| `mimic-retry.sh` | `calc-delay`, `is-retryable`, `exec -- ...` | ms ou exit code |
| `mimic-guardrails.sh` | `list`, `similar`, `format` | JSON opcional; auto-sync via snapshot |
| `mimic-gutter.sh` | `check` | JSON gutter |
| `mimic-metrics.sh` | `summarize`, `trend`, `last` | JSON; auto-sync via snapshot se local-saga vazio |
| `mimic-validate.sh` | `validate-note`, `validate-output`, `validate-context`, `schemas` | exit 0/1 + JSON missing |
| `mimic-mirror.sh` | `mirror-all`, `mirror-guardrails`, `mirror-progress` — cada um: `<workspace> <project_name>` | escreve `.mimic/*.md`; auto-sync via snapshot |

### 7.1 Bridge MCP→local-saga (snapshot)

Subagents gravam notes no saga MCP via tools MCP. Scripts shell leem de local-saga. Para manter coerencia, o **controlador** deve criar um snapshot apos cada iteracao:

1. a tool MCP `mcp__mcp-saga__note_list` com `related_entity_type: "project"`, `related_entity_id: <id>`
2. Gravar o JSON resultante em `.mimic/mcp-notes-snapshot.json` (Write tool)
3. Scripts que leem notes (`mimic-metrics.sh`, `mimic-mirror.sh`, `mimic-guardrails.sh`) detectam o snapshot e fazem auto-import via `mimic-sync.sh pull`

Alternativa explicita: `cat .mimic/mcp-notes-snapshot.json | mimic-sync.sh pull <workspace>`

## 8. Integracao com ecossistema

Dentro de cada iteracao o subagent pode seguir: /scrapforge:test-driven-agentic-development, /scrapforge:commit-message, /scrapforge:expert-pull-request (se PR no fim), /scrapforge:saga-session (convencoes MCP), /scrapforge:verification-before-completion antes de afirmar conclusao.

### 8.1 Validacao local via baseline-assessment

Ao fim de cada iteracao com alteracoes significativas ao staged tree, o subagent invoca `verify-diff` no dispatcher da baseline (path canonico alinhado a /scrapforge:baseline-assessment):

```bash
BASELINE_PLUGIN_DIR="${BASELINE_PLUGIN_DIR:-$HOME/.claude/plugins/local/scrapforge}"
bash "$BASELINE_PLUGIN_DIR/skills/utilitarios/baseline-assessment/scripts/baseline-check.sh" verify-diff --project-path "${REPO_ROOT:-.}" --scope=staged
```

(skill /scrapforge:baseline-assessment) antes de sinalizar COMPLETE. O mapeamento de exit code para sinal do loop e:

| Exit code | `gate_decision` | Sinal do mimic-loop |
|---|---|---|
| 0 | `pass` | Prosseguir para COMPLETE (pressupoe a precondicao da secao 3.2: `task_list` confirma todas as tasks `done`) |
| 1 | `fail` | Sinal **GUTTER** (regressao real no diff — nao-transitoria, +1 no contador de falhas). NAO usar DEFER: regressao nao e retryable e re-tentar nao a corrige |
| 2 | `warn` | Registrar observacao e prosseguir com COMPLETE (falha pre-existente, flaky ou sem baseline); COMPLETE ainda exige a precondicao da secao 3.2 (`task_list`), alem do gate |
| 3 | erro nao tratavel | Escalar via GUTTER |

Comportamento por categoria efetiva (retornada pelo proprio `verify-diff`):

- `saudavel` / `legado-estavel` / `legado-docker-dependent` com Docker ready: gate completo (lint + testes impactados + coverage do diff)
- `legado-docker-dependent` com Docker off: gate reduzido automaticamente para o que nao depende de Docker
- `legado-critico` / `sem-infra`: `verify-diff` roda apenas lint; controlador prossegue COMPLETE mesmo em `warn` pois testes sao gate remoto

**Restricoes:**

- NAO invocar `assess` explicitamente dentro de uma iteracao — e caro e duplica o trabalho do /scrapforge:scrapforge-forge pre-execucao. Sempre `verify-diff` (que pode disparar `assess` implicito apenas quando nao ha baseline persistido, conforme spec da baseline).
- NAO bloquear iteracao por `gate_decision = warn` alem de registrar observacao no saga.
- Se `environment_state` mudar durante o loop (ex.: Docker caiu), `verify-diff` recomputa `category_effective` sem intervencao — degradacao graciosa automatica.

## 9. Fallback sem MCP e sincronizacao

Se `mcp-saga` nao estiver acessivel a partir dos scripts shell, `mimic-saga.sh` usa `.mimic/local-saga/state.json`. O agente na sessão do Claude Code deve preferir **tools MCP** quando disponiveis.

**Sincronizacao MCP→local-saga:** Apos cada iteracao (ou bloco de iteracoes), o controlador grava um snapshot:
1. a tool MCP `mcp__mcp-saga__note_list` (filtrado por projecto) → JSON
2. `Write` o JSON em `.mimic/mcp-notes-snapshot.json`
3. Scripts (`mimic-metrics.sh`, `mimic-mirror.sh`, `mimic-guardrails.sh`) detectam o snapshot e importam automaticamente via `mimic-sync.sh pull`

**`mimic-sync.sh`** tambem suporta:
- `clear <workspace> --project-name <n> [--keep-guardrails]` — limpa notes do local-saga
- `status <workspace>` — mostra contagem de notes no local-saga

**`mimic-init.sh --clean-saga`** — alem de recriar `.mimic/`, limpa notes nao-guardrail do local-saga e remove snapshot MCP. Util para smoke tests iterativos.

Nunca tratar ficheiros locais como fonte da verdade em detrimento do saga quando ambos divergem e o saga esta saudavel.

## 10. Parametros configuraveis

| Parametro | Default sugerido | Notas |
|-----------|------------------|-------|
| `max_iterations` | 30 | Teto de iteracoes do loop; atingi-lo sem COMPLETE encerra como `incomplete` (secao 3) |
| `branch` | (herdado do fluxo) | opcional |
| `pr` | false | abrir PR apenas se pedido |
| `mode` | loop | loop \| single-iteration \| parallel |
| `base_delay` | 1s | retry |
| `max_retries` | 5 | retry |

## 11. Escalacao ao humano

Quando **3 falhas reais consecutivas** (GUTTER genuino, bloqueio repetido, impossibilidade tecnica), parar o loop e apresentar: estado das tasks, ultimos sinais, trechos de `blocker`/`context`, comandos ja tentados, e hipoteses de desbloqueio. Nao continuar iteracoes ate orientacao.

## 12. Referencia a templates

| Ficheiro | Uso |
|----------|-----|
| `templates/prompt-iteration.md` | Subagent sequencial |
| `templates/prompt-parallel.md` | Subagent paralelo |
| `templates/guardrails-initial.md` | Texto dos 3 Signs iniciais |
| `templates/task-template.md` | Formato de tasks markdown + metadados SDD |

---

**Nota:** A skill `scrapforge:ralph-wiggum-loop` foi **deprecated** (removida em commit a147075); usar /scrapforge:mimic-loop para novos fluxos.
