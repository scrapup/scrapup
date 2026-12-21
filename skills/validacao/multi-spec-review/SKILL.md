---
name: multi-spec-review
description: Use quando precisar de review completo multi-perspectiva, validacao completa de codigo, review consolidado, ou avaliacao por multiplas specs (9 lentes) em paralelo.
metadata:
  obsidian_identifier: scrapforge:multi-spec-review
---

# Review Consolidado Multi-Spec

**Uma review, nove perspectivas, um report unificado.** Monte o contexto uma unica vez (scripts
deterministicos), despache os 9 agents em paralelo com o mesmo review pack inline, valide os
retornos, deduplique e consolide. Cada agent permanece autocontido e invocavel standalone.

## Idioma

Output em **Portugues do Brasil (PT-BR)**. Termos tecnicos consagrados em ingles mantidos na
forma original (endpoint, deploy, commit, pipeline, DTO, mock).

## Modos de operacao

**PR Review:** chamador solicitou review de PR (ex.: /scrapforge:expert-pull-request). Escopo via
`msr-scope.sh --mode pr`. Publicacao na PR segue /scrapforge:expert-pull-request.

**Validacao:** forge secao 9, utilizador directo, ou qualquer contexto sem review de PR. Escopo via
`--mode validate` com `--files` ou diff recente.

Selecao de modo: **proposito da invocacao**, nao a existencia de PR no repo. Quando o proposito
nao for declarado pelo chamador e nao houver PR aberta inequivocamente associada, **perguntar ao
utilizador** (PR Review vs Validacao); na ausencia de resposta, assumir **Validacao** (escopo mais
restrito, sem publicacao na PR).

## Catalogo de regras de negocio (RN)

Autoridade normativa citada no corpo. Cada RN abaixo esta fundamentada no comportamento real do
pipeline e dos agents; nao ha catalogo externo. RN sem definicao localizavel seria marcada
"(a confirmar)" — nenhuma esta.

| RN | Regra |
|---|---|
| **RN-02** | Pack acima do teto (default 120k tokens) **nunca** e degradado automaticamente: pausar e aplicar questionario ao utilizador, que decide reduzir escopo ou prosseguir. Protocolo: [`references/budget-protocol.md`](references/budget-protocol.md). |
| **RN-03** | Toda lacuna de cobertura (algo essencial ausente do pack que o agent nao pode verificar) e declarada em `metrics.limitations_noted`; o agent **nunca** explora alem do limite recebido para suprir a lacuna. |
| **RN-05** | Leitura excepcional do agent e limitada a 3 usos, so para algo essencial ausente do pack, e cada uso e registado em `metrics.exceptional_reads`. Acima de 3, warning em metrics e confianca reduzida; nao ha exploracao livre. |
| **RN-07** | Trabalho deterministico (escopo, pack, orcamento, dedup, validacao) e feito por scripts `msr-*.sh`, com **zero consumo de modelo**. O orquestrador invoca os scripts pelo path canonico; nao reimplementa a logica em prosa. |
| **RN-11** | Qualquer falha na montagem do pack (`exit != 0`) **aborta** a execucao. Proibido degradar silenciosamente para o modo antigo (lista de arquivos + exploracao livre por agent). Matriz: [`references/pipeline-failures.md`](references/pipeline-failures.md). |
| **RN-13** | A telemetria global (projeto saga `scrapforge`) e escrita **somente pelo orquestrador**, ao fim de cada review. Agents nunca escrevem nela. Schema: [`references/telemetry-schema.md`](references/telemetry-schema.md). |
| **RN-14** | O total de `limitations_noted` por agent e o indicador de qualidade da review (proxy inverso da confianca na cobertura): quanto mais limitacoes, menor a confianca. Reportado no resumo consolidado. |

## Pipeline deterministico (pre-dispatch)

Path canonico dos scripts (RN-07 — zero consumo de modelo):

```bash
MSR_DIR="${BASELINE_PLUGIN_DIR:-$HOME/.claude/plugins/local/scrapforge}/skills/validacao/multi-spec-review/scripts"
REPO="<path do repositorio alvo>"
```

| Passo | Comando | Saida |
|---|---|---|
| 1. Escopo | `bash "$MSR_DIR/msr-scope.sh" --mode pr\|validate --repo "$REPO" [--base development] [--files "a,b"] --json` | `scope.json` |
| 2. Pack | `bash "$MSR_DIR/msr-pack.sh" --repo "$REPO" --scope scope.json --mode pr\|validate --out "$REPO/.msr/"` | `pack-{ts}.md` + `.json` |
| 3. Orcamento | `bash "$MSR_DIR/msr-budget.sh" --manifest "$REPO/.msr/pack-{ts}.json"` | JSON com `over_budget`, `options[]` |

**Guarda escopo vazio:** se `files: []` apos filtro, abortar com mensagem explicita e **causa
diferenciada por modo** — nao criar projeto saga nem despachar agents:

- **Modo validate** — escopo vazio e sempre erro de entrada. Abortar: "Escopo vazio: nenhum
  ficheiro casou com `--files`/diff recente. Verifique o range ou a lista informada."
- **Modo pr, diff vazio legitimo** (PR sem codigo revisavel — so docs/lockfile/binarios, ou PR sem
  commits de codigo): abortar sem erro: "PR sem codigo revisavel; nada a avaliar." Nao e falha.
- **Modo pr, filtro excluiu tudo** (havia codigo no diff, mas `scope.json` reporta exclusao total
  por padrao de filtro): abortar como erro: "Filtro de escopo excluiu todos os ficheiros do diff;
  revise os padroes de exclusao." Distinguir via `scope.json` (diff bruto nao-vazio + `files: []`).

**Falha de script (exit != 0):** abortar com stderr no chat. **Proibido** fallback para
exploracao livre por agents (RN-11). Matriz completa:
[`references/pipeline-failures.md`](references/pipeline-failures.md).

**Pack > 120k tokens:** pausar e aplicar questionario ao utilizador (RN-02). Protocolo:
[`references/budget-protocol.md`](references/budget-protocol.md). Registar decisoes em
`budget_actions`.

## Agents e specs (9 lentes)

Todas activadas por default; utilizador pode excluir com instrucao explicita.
Invocacao: `subagent_type: "scrapforge:reviewer-{name}"`, `readonly: true`.

| Agent | Perspectiva | Tier | Dims |
|---|---|---|---|
| `reviewer-security` | OWASP, auth, secrets, supply chain | 1 | 11 |
| `reviewer-qa` | Correctness, edge cases, testabilidade | 2 | 10 |
| `reviewer-ethics` | LGPD, dark patterns, fairness, OSS | 2 | 10 |
| `reviewer-performance` | Queries, memory, N+1, caching | 3 | 10 |
| `reviewer-architecture` | SOLID, camadas, NestJS, contratos | 3 | 10 |
| `reviewer-observability` | Logs, traces, metricas, masking | 3 | 10 |
| `reviewer-testing` | Cobertura, AAA, mocking, flaky | 4 | 10 |
| `reviewer-clean-code` | Naming, DRY, type safety | 4 | 10 |
| `reviewer-homogeneity` | Convencoes, baseline legado | 5 | 10 |

Frontmatter dos 9 agents: `tools: Read`, `model: inherit`. Guia de prompts:
[`agent-structure.md`](agent-structure.md).

---

## Layer 1 — Orquestracao

### 1.1 Registrar no mcp-saga

Convencoes: /scrapforge:saga-session secao Registro de Colecoes.

```
project_create: { name: "review:{repo}:{timestamp}", tags: ["multi-spec-review"] }
```

Por spec activada: `epic_create` + `task_create` (status `todo`).

**Saga indisponivel (1.1/1.2):** se o mcp-saga falhar nas etapas iniciais, **prosseguir sem
bloco de saga** — sem projeto/epic/task, sem contexto N-1, sem precedentes; registar a falha no
resumo operacional (3.3) e seguir com o review. O review nunca aborta por indisponibilidade do
saga; aborta apenas por falha de pipeline (RN-11).

### 1.2 Pre-check baseline (/reviewer-homogeneity)

`project_list` → `homogeneity:{repo}`. Se ausente: dispatch homogeneity com `first-scan: true`,
executar `saga_writes` retornadas (1.6), depois dispatch paralelo dos restantes. Se `project_list`
falhar (saga indisponivel), tratar como ausente: dispatch homogeneity com `first-scan: true`.

### 1.2.1 Carregar contexto anterior

| Agent | Dados saga | Injectar no dispatch |
|---|---|---|
| testing | `test-graph:{repo}`, metricas N-1, `baseline-check.sh report` | Grafo + baseline |
| homogeneity | `homogeneity:{repo}` notes | Baseline por dimensao |
| Demais | `note_search` metrics no ultimo `review:{repo}:*` | Confidence/limitations N-1 |

Fallback: sem contexto, omitir bloco (primeira execucao).

### 1.2.2 Carregar BASELINE_OVERRIDES (todos os agents)

BASELINE_OVERRIDES sao gravados **por projeto no saga** (mecanismo `override set` da skill /scrapforge:baseline-assessment, persistido em `test-config:{repo}`). **O orquestrador faz a leitura no saga e dispacha a informacao aos agents** — o agent **nunca** captura do saga diretamente (os reviewers sao read-only e operam apenas sobre o que recebem no dispatch).

1. Obter overrides ativos via dispatcher da /scrapforge:baseline-assessment:
   ```bash
   BASELINE_PLUGIN_DIR="${BASELINE_PLUGIN_DIR:-$HOME/.claude/plugins/local/scrapforge}"
   bash "$BASELINE_PLUGIN_DIR/skills/utilitarios/baseline-assessment/scripts/baseline-check.sh" report --project-path "${REPO:-.}"
   ```
   Consumir o campo `overrides_active` (alem de `category_effective`).
2. Injectar `overrides_active` + `category_effective` no **bloco BASELINE_OVERRIDES** do dispatch (secao 1.4), para **todos** os agents.

Fallback: sem overrides ativos, omitir o bloco.

### 1.3 Executar pipeline e validar orcamento

1. Passos 1-3 da tabela Pipeline (gravar paths de `pack.md` e `pack.json`)
2. Se `over_budget`: loop do questionario ate pack aceite ou decisao explicita de prosseguir
3. Ler conteudo integral de `pack.md` para injectar no dispatch

### 1.4 Dispatch paralelo (single-shot)

Despachar todos os agents activados numa unica mensagem (parallel tool calls).
Cada agent recebe o **pack completo inline** — nao enviar apenas lista de paths.

**Template de dispatch:**

```
Modo: {PR Review | Validacao}
Pack de review (contexto completo — nao explore o repositorio):

{conteudo_integral_do_pack}

Contexto anterior (saga):
{bloco_de_contexto_especifico_do_agent ou omitir}

BASELINE_OVERRIDES (lido do saga pelo orquestrador — nao consulte o saga):
{overrides_active + category_effective ou omitir}

Regras de operacao:
- Avalie TODAS as suas dimensoes sobre o pack acima em UMA unica resposta.
- Respeite os BASELINE_OVERRIDES: nao reporte findings sobre validacoes/scripts intencionalmente
  desativados ou substituidos pelo override, nem exija o que a `category_effective` torna inaplicavel
  (ex.: testes que exigem infra indisponivel em `legado-critico`/`sem-infra`).
- Read e excecao: maximo 3 usos, somente para algo essencial ausente do pack.
  Registre cada uso em metrics.exceptional_reads.
- O que nao puder verificar: declare em metrics.limitations_noted (nunca explore alem do limite).
- Pack em {path_do_pack} para referencia das leituras excepcionais.
- Retorne exclusivamente o JSON definido no seu prompt. Nenhum texto fora do bloco.
```

Resolucao dos blocos opcionais: substituir cada `{... ou omitir}` pelo conteudo real quando houver
dado; quando nao houver, **remover a linha inteira do rotulo** (nao deixar `{... ou omitir}` nem
rotulo orfao no prompt). Exemplo — agent sem contexto saga e sem overrides: as linhas "Contexto
anterior (saga):" e "BASELINE_OVERRIDES ...:" e seus placeholders sao removidas; o prompt entregue
contem apenas Modo, Pack e Regras de operacao.

Homogeneity com `first-scan: true`: usar instrucao do agent em vez do template acima.

### 1.5 Validar retorno e registrar conclusao

Por cada retorno:

```bash
bash "$MSR_DIR/msr-validate.sh" --schema agent-return --file retorno.json
```

- Valido: `task_update done`, `epic_update completed`, `note_save findings:{spec}`
- Invalido: **re-dispatch unico** com mesmo pack; segunda falha → spec failed

### 1.6 Tratamento de falha de agent

1. `task_update blocked` + `comment_add` com erro
2. Re-dispatch uma vez (1.5); segunda falha → failed
3. Consolidar com specs que retornaram
4. Tier 1-2 failed → decisao **NO-GO** automatica
5. Tier 3-5 failed → report parcial com aviso

---

## Layer 2 — Avaliacao single-shot

**Unidade de trabalho:** 1 agent, todas as dimensoes, pack completo, **1 turno**.

Agents nao exploram o repo (sem Grep/Glob/Bash). Contexto = pack + ate 3 `Read` excepcionais
registados em `metrics.exceptional_reads`. Lacunas → `metrics.limitations_noted` (RN-03, RN-05).

`saga_writes`: testing e homogeneity declaram operacoes; orquestrador executa em 3.3.2.

### Formato de retorno do agent

**Schema canonico:** [`scripts/schemas/agent-return.schema.json`](scripts/schemas/agent-return.schema.json)
(JSON Schema draft-07) — fonte unica de campos, tipos, obrigatoriedade e enums. Validacao executavel
via `msr-validate.sh --schema agent-return`. Resumo dos campos de topo:

| Campo | Tipo | Obrigatorio | Valores / notas |
|---|---|---|---|
| `spec` | string | sim | Nome do agent (ex.: `reviewer-qa`) |
| `dimensions_evaluated` | string[] | sim | Dimensoes efetivamente avaliadas |
| `findings` | object[] | sim | Vazio quando nada encontrado; item conforme `finding` no schema |
| `positives` | object[] | sim | Minimo 1 `praise:` por agent |
| `decision` | string | sim | Enum: `GO` \| `GO_CONDITIONAL` \| `NO-GO` |
| `conditions` | string[] | sim | Preenchido so em `GO_CONDITIONAL`; `[]` nos demais |
| `metrics` | object | sim | Bloco obrigatorio (ver abaixo) |
| `saga_writes` | object[] | sim | `[]` quando o agent nao escreve no saga |

Cada `finding` exige `id`, `severity` (enum `Blocker`\|`Critical`\|`Major`\|`Minor`\|`Nit`),
`cc_label`, `dimension`, `file`, `observation`; `line`/`impact`/`suggestion`/`suggested_change`/
`spec_metadata` opcionais. `metrics` exige `files_in_scope`, `files_evaluated`,
`dimensions_evaluated_count`, `findings_count`, `findings_by_severity`, `positives_count`,
`confidence_self_assessment`; `turns`, `exceptional_reads` e `limitations_noted` sao extensoes
(formato `{file, reason}`; consolidador aceita strings legadas).

`spec_metadata` por lente: CWE/OWASP (security), baseline (homogeneity), signal (observability),
etc. Schema por lente em cada `agents/reviewer-*.md`.

---

## Layer 3 — Consolidacao

### 3.1 Agregar e dedup mecanico

1. Validar todos os retornos (1.5)
2. Dedup mecanico cross-spec:

```bash
bash "$MSR_DIR/msr-dedup.sh" --findings <dir com retornos JSON>
```

3. Usar grupos `file:line` como candidatos; dedup semantico e resolucao de tiers continuam
   conforme [`dedup-rules.md`](dedup-rules.md)

### 3.2 Contradicoes e precedentes

**Tiers:** 1 security → 2 qa/ethics → 3 perf/arch/obs → 4 testing/clean → 5 homogeneity.

**Precedentes:** projeto `contradiction-precedents:{repo}`, note tipo `decision`. Consultar antes
de escalar.

**Escalacao:** contradicoes nao resolvidas → `AskUserQuestion` (todas numa chamada), **PAUSAR**,
persistir precedente, so entao gerar report. Nunca report com contradicoes pendentes.

Comentario preventivo sugerido: `// Trade-off: {spec_a} vs {spec_b} — {resumo}`.

### 3.3 Gerar report

Template: [`consolidation-template.md`](consolidation-template.md). Tom: /scrapforge:cnv.

**Indicador de qualidade (RN-14):** total de `limitations_noted` por agent + detalhe no resumo.
Quanto mais limitacoes, menor a confianca na cobertura.

**Resumo operacional inclui:** `pack_tokens`, `budget_actions`, leituras excepcionais, specs
failed, dedup mecanico (grupos), falhas saga.

### 3.3.1 Persistir metricas (review)

```
note_save: { project_id: review, title: "metrics:review-summary", type: "metrics",
  content: { timestamp, repo, pack_tokens, pack_sections, budget_actions,
    agents: { "reviewer-qa": { ...metrics, turns, exceptional_reads, limitations_count } } } }
```

Note **nao deletada** no cleanup.

### 3.3.2 Telemetria global (projeto `scrapforge`)

Escrita **somente pelo orquestrador** (RN-13). Schema:
[`references/telemetry-schema.md`](references/telemetry-schema.md).

```
note_save: { project: "scrapforge", title: "telemetry:{repo}:{ts}", type: "metrics", content: {...} }
```

Se saga indisponivel: registar falha no resumo; nao interromper report.

### 3.3.3 Executar saga_writes

Agregar `saga_writes` de todos os agents. Validar mapeamento:

| Agent | Projetos permitidos |
|---|---|
| testing | `test-graph:{repo}` |
| homogeneity | `homogeneity:{repo}` |
| Demais | nenhum (`[]` obrigatorio) |

Rejeitar escritas invalidas com warning no report. Falha MCP: registar, continuar restantes.

### 3.4 Cleanup

1. `note_delete` de notes `findings:*` no projeto review
2. Manter notes `metrics:*`
3. `project_update` → archived

**NAO tocar:** `homogeneity:`, `contradiction-precedents:`, `test-graph:`, `test-config:`,
`architecture-decisions`, **`scrapforge`** (telemetria global).

---

## Isolamento no mcp-saga

| Projeto | Lifecycle | Cleanup |
|---|---|---|
| `review:{repo}:{ts}` | Temporario | Archived; findings deletados |
| `homogeneity:{repo}` | Persistente | Nunca |
| `contradiction-precedents:{repo}` | Persistente | Nunca |
| `test-graph:{repo}` | Persistente | Nunca |
| `scrapforge` | Persistente (telemetria) | Nunca |

---

## Decisao go/no-go consolidada

Blocker ou Critical em qualquer spec → **NO-GO**. Major sem Blocker/Critical → **GO_CONDITIONAL**.
Caso contrario → **GO**. Specs Tier 1-2 failed → NO-GO automatico. Decisao mais restritiva vence.

---

## Integracao

| Skill | Papel |
|---|---|
| /scrapforge:dispatching-parallel-agents | Dispatch paralelo dos 9 agents |
| /scrapforge:saga-session | Convencoes saga, lifecycle |
| /scrapforge:cnv | Tom dos findings |
| /scrapforge:expert-pull-request | Publicacao na PR (multi-spec-review nao publica) |
| `reviewer-*` | Agents autocontidos |

---

## Quando usar / nao usar

**Usar:** review completo, multi-perspectiva, validacao pre-PR, forge secao 9.

**Nao usar:** uma spec so (invocar agent directo), linters, SDD sem codigo, review de artefactos
SDD (/scrapforge:scrapforge-blueprint).

---

## Anti-patterns

| Anti-pattern | Porque e problema |
|---|---|
| Rodar so algumas specs sem pedido | Overhead minimo vs perda de cobertura — 9 por default |
| Report antes de resolver contradicoes | Gera confusao e decisoes contraditorias |
| Ignorar precedentes | Re-perguntar frustracao ja resolvida |
| Modificar codigo durante review | Readonly — sugestoes no report apenas |
| Fallback para exploracao se pack falhar | Viola RN-11; mascara falha do pipeline |
| Degradacao automatica de pack | RN-02 exige decisao do utilizador |
