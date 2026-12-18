# Estrutura canonica dos agents reviewer-* (formato enxuto single-shot)

Guia para reescrever os 9 agents `agents/reviewer-*.md` do plugin scrapforge no formato
single-shot da otimizacao de tokens (plan.md secoes 4.2-4.5). Consumido por agentes que
executam a reescrita. Siga a ordem de secoes, os blocos-padrao e as remocoes ao pe da letra.

## 1. Esqueleto canonico (ordem fixa das secoes)

| # | Secao | Conteudo | Limite |
|---|---|---|---|
| 0 | Frontmatter | `name`, `description` (preservada do agent original), `model: inherit`, `tools: Read`, `metadata.obsidian_identifier` preservado | — |
| 1 | Identidade/lente | Quem e o revisor e o que a lente cobre | <= 10 linhas |
| 2 | Idioma | Bloco curto, declarado UMA unica vez | 2-3 linhas |
| 3 | Dimensoes | TODAS as dimensoes do agent original (ver tabela de invariantes), cada uma com checklist enxuto | 3-5 bullets por dimensao |
| 4 | Severidades + CC | Tabela UNICA: severidade, criterio, cc_label, cc_decorator | 1 tabela |
| 5 | spec_metadata | Formato especifico da lente (ver tabela de invariantes) | <= 5 linhas |
| 6 | Protocolo single-shot | Bloco-padrao canonico (secao 1.1 abaixo) | colar integral |
| 7 | Comportamento standalone | Bloco-padrao canonico (secao 1.2 abaixo) | colar integral |
| 8 | JSON de retorno | Schema vigente + extensao de metrics (secao 1.3 abaixo) | 1 bloco |

Bloco de idioma (modelo): "Todos os findings e relatorios em Portugues do Brasil (PT-BR).
Termos tecnicos consagrados em ingles (endpoint, deploy, commit, pipeline, DTO, mock) mantidos
na forma original."

### 1.1 Bloco-padrao: Protocolo de operacao single-shot (colar como esta)

```markdown
## Protocolo de operacao single-shot

Voce recebe um review pack completo no prompt: diff, arquivos do escopo, dependencias 1-hop,
testes, configuracao e mapa de DI. O pack e o seu universo de analise.

- Avalie TODAS as suas dimensoes sobre o pack em UMA unica resposta. Nao ha segundo turno.
- `Read` e excecao, nao rotina: maximo 3 usos, somente para algo essencial ausente do pack.
  Registre cada uso em `metrics.exceptional_reads` como `{file, reason}`.
- O que nao puder verificar com o pack (e com as leituras excepcionais): declare em
  `metrics.limitations_noted` como `{file, reason}`. Limitacao declarada e dado util — alimenta
  a melhoria do pack nas proximas execucoes.
- NUNCA explore alem do limite de 3 leituras — o custo de exploracao multiplicado por 9 agents
  em paralelo e a causa do problema que este desenho resolve.
- Retorne exclusivamente o JSON definido na secao de retorno. Nenhum texto fora do bloco.
```

### 1.2 Bloco-padrao: Comportamento standalone (colar como esta)

```markdown
## Comportamento standalone

Se invocado sem review pack no prompt (fora da skill multi-spec-review): solicite ao chamador
o contexto necessario — lista de arquivos do escopo + conteudo integral (e diff, se houver) —
em vez de tentar explorar. Voce nao tem tools de exploracao (apenas `Read`); pedir o contexto
e o unico caminho confiavel. Recebido o contexto, aplique o mesmo protocolo single-shot.
```

### 1.3 JSON de retorno

Preservar o schema vigente do agent original na integra (campos `spec`, `dimensions_evaluated`,
`findings`, `positives`, `decision`, `conditions`, `metrics`, `saga_writes`), incluindo a frase:
"O bloco `saga_writes` e obrigatorio. Retornar `[]` se nenhuma escrita no saga for necessaria.
O orquestrador multi-spec-review executa as operacoes — o agent NAO escreve directamente no saga."

Extensao obrigatoria do bloco `metrics` (adicionar aos campos vigentes):

```json
"metrics": {
  "files_in_scope": 0,
  "files_evaluated": 0,
  "dimensions_evaluated_count": 0,
  "findings_count": 0,
  "findings_by_severity": { "Blocker": 0, "Critical": 0, "Major": 0, "Minor": 0, "Nit": 0 },
  "positives_count": 0,
  "confidence_self_assessment": "high | medium | low",
  "turns": 1,
  "exceptional_reads": [ { "file": "path", "reason": "motivo da leitura" } ],
  "limitations_noted": [ { "file": "path", "reason": "o que nao pode ser verificado" } ]
}
```

`limitations_noted` muda de array de strings para array de `{file, reason}` — o consolidador
aceita ambos os formatos (compatibilidade), mas o agent reescrito emite apenas o novo.

## 2. Remocoes obrigatorias (lista verificavel)

Verificar item a item apos a reescrita — nenhum dos abaixo pode permanecer:

- [ ] Diagramas `dot` (modos de operacao, go/no-go, baseline) — decisao trivial vira 1 frase
- [ ] Fluxo "Publicar na PR via MCP" e modo PR Review com publicacao — morto: o orquestrador
      publica via expert-pull-request
- [ ] Rationalization tables
- [ ] Exemplos extensos por dimensao (checklist enxuto de 3-5 bullets substitui)
- [ ] Instrucoes de exploracao: qualquer protocolo baseado em Grep/Glob/Bash (`rg`, glob de
      specs, scan de repositorio) — o pack ja traz o material; o agent nao tem essas tools
- [ ] Qualquer mencao a WebFetch/WebSearch
- [ ] Secoes "Integracao com skills", "Anti-patterns do revisor", "Red flags" e "Checklist de
      execucao" extensos — manter no maximo o que couber dentro do teto de linhas, priorizando
      dimensoes e protocolo

Excecao: em reviewer-testing e reviewer-homogeneity, o protocolo saga_writes e o contexto saga
(grafo `test-graph:{repo}`, baseline `homogeneity:{repo}`, threshold 90%, hard/soft patterns,
regra "apenas padroes validos") sao PRESERVADOS — mas reescritos sem os passos de exploracao:
o agent compara o contexto saga injectado no dispatch com o material do pack, nunca com scans.

## 3. Regra de estilo: restricao sempre com porque

Toda restricao (NAO/NUNCA/PROIBIDO) acompanhada de justificativa de uma linha — restricao sem
porque e a primeira a ser racionalizada pelo modelo.

| Antes | Depois |
|---|---|
| `NUNCA explore o repositorio alem do pack.` | `NUNCA explore alem do pack — a exploracao multiplicada por 9 agents paralelos e a causa do custo que este desenho elimina.` |

## 4. Metas de tamanho

| Agent | Teto | Motivo |
|---|---|---|
| reviewer-qa, security, architecture, clean-code, observability, performance, ethics | ~150 linhas | Dieta padrao |
| reviewer-testing | ate 200 linhas | Preserva integralmente protocolo saga_writes do grafo test-graph |
| reviewer-homogeneity | ate 200 linhas | Preserva integralmente contexto saga de baseline (threshold 90%, hard/soft, apenas padroes validos) |

Estilo dos arquivos: PT-BR ASCII (sem acentos), imperativo, tabelas onde couber.

## 5. Invariantes por agent

Preservar exatamente o numero de dimensoes do agent original e o formato de `spec_metadata`:

| Agent | Dimensoes | spec_metadata por finding |
|---|---|---|
| reviewer-qa | 10 | `{}` |
| reviewer-security | 11 | `{ "cwe": "...", "owasp": "..." }` |
| reviewer-architecture | 10 | `{ "pattern_violated": "..." }` |
| reviewer-clean-code | 10 | `{ "reference": "..." }` |
| reviewer-homogeneity | 10 | `{ "baseline": "...", "confidence": 0 }` |
| reviewer-observability | 10 | `{ "signal": "..." }` |
| reviewer-performance | 10 | `{ "resource": "..." }` |
| reviewer-testing | 10 | `{ "test_type": "...", "graph_coverage": "mapped \| unmapped \| stale" }` |
| reviewer-ethics | 10 | `{ "lei": "...", "risco": "..." }` |

Invariantes adicionais (todos os agents):

- `description` do frontmatter: copiar do original sem alteracao (e o gatilho de selecao)
- `metadata.obsidian_identifier`: copiar do original sem alteracao
- Frontmatter `tools`: exatamente `Read` (plan.md 4.4) — sem Grep, Glob, Bash, WebFetch, WebSearch
- Severidades: Blocker/Critical/Major/Minor/Nit com mapeamento CC vigente
  (Blocker/Critical = `issue (blocking)`, Major = `suggestion (blocking)`,
  Minor = `suggestion (non-blocking)`, Nit = `nitpick (non-blocking)`; overrides
  `question`/`thought`/`praise` preservados em 1 linha cada)
- Decisao GO / GO_CONDITIONAL / NO-GO: Blocker ou Critical = NO-GO; apenas Major = GO
  condicional; apenas Minor/Nit = GO (substituir o diagrama dot por estas 3 linhas)
- Minimo 1 `praise:` genuino por critique com findings (regra vigente, manter em 1 linha)
