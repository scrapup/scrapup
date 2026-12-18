# Template do Report Consolidado

Template para gerar o output final do multi-spec-review. O orquestrador preenche os placeholders apos a Layer 3 (Consolidacao) completar dedup e resolucao de contradicoes.

---

## Estrutura do Report

```markdown
## Review Consolidado Multi-Spec

**Repositorio:** {repo}
**Escopo:** {N arquivos} | PR #{number} | diretorio {path}
**Specs avaliadas:** {lista das specs ativadas, separadas por virgula}
**Specs excluidas:** {lista ou "nenhuma"}
**Data:** {timestamp}

---

### 1. Decisao

**Veredicto: {GO | GO_CONDITIONAL | NO-GO}**
**Motivo:** {spec que bloqueou + finding mais critico, ou "Nenhum Blocker/Critical encontrado"}
**Condicoes para liberacao:** {lista de findings Major+ que devem ser resolvidos, ou "Nenhuma"}

---

### 2. Matriz de Severidade

| Severidade | QA | Security | Architecture | Clean Code | Observability | Performance | Testing | Homogeneity | Ethics | TOTAL |
|---|---|---|---|---|---|---|---|---|---|---|
| Blocker | {n} | {n} | {n} | {n} | {n} | {n} | {n} | {n} | {n} | {total} |
| Critical | {n} | {n} | {n} | {n} | {n} | {n} | {n} | {n} | {n} | {total} |
| Major | {n} | {n} | {n} | {n} | {n} | {n} | {n} | {n} | {n} | {total} |
| Minor | {n} | {n} | {n} | {n} | {n} | {n} | {n} | {n} | {n} | {total} |
| Nit | {n} | {n} | {n} | {n} | {n} | {n} | {n} | {n} | {n} | {total} |

Specs excluidas aparecem com "-" em todas as celulas.
Specs avaliadas com 0 findings aparecem com "0" em todas as celulas (a spec participou da avaliacao e nao encontrou problemas — diferente de excluida).

---

### 3. Contradicoes Encontradas

{Se nenhuma contradicao: "Nenhuma contradicao detectada entre specs."}

{Para cada contradicao resolvida pela matriz:}

#### [CONTRADICAO RESOLVIDA] {Spec-A} vs {Spec-B}: {Titulo curto}

**Arquivo:** `{path/to/file.ts}:{linha}`
**{Spec A} diz:** {sugestao A}
**{Spec B} diz:** {sugestao B}
**Resolucao:** Matriz de tiers (Tier {X} > Tier {Y})
**Acao:** {finding da Spec A mantido, finding da Spec B descartado}

{Para cada contradicao resolvida por precedente:}

#### [CONTRADICAO RESOLVIDA POR PRECEDENTE] {Spec-A} vs {Spec-B}: {Titulo curto}

**Arquivo:** `{path/to/file.ts}:{linha}`
**{Spec A} diz:** {sugestao A}
**{Spec B} diz:** {sugestao B}
**Resolucao:** Precedente no saga (decisao de {data_original})
**Acao:** {finding mantido conforme precedente}

{Para cada contradicao resolvida pelo utilizador:}

#### [CONTRADICAO RESOLVIDA PELO UTILIZADOR] {Spec-A} vs {Spec-B}: {Titulo curto}

**Arquivo:** `{path/to/file.ts}:{linha}`
**{Spec A} diz:** {sugestao A}
**{Spec B} diz:** {sugestao B}
**Resolucao:** Decisao do utilizador
**Acao:** {finding mantido, descartado ou ambos com trade-off}
**Documentacao sugerida:**
```{linguagem}
// Trade-off: {spec_a} vs {spec_b} — {resumo}. Ver contradiction-precedents saga.
```

---

### 4. Findings por Arquivo

{Para cada arquivo com findings, ordenados por quantidade de Blocker+Critical desc:}

#### `{path/to/file.ts}`

{Para cada finding, ordenados por severidade (Blocker primeiro):}

##### {cc_label} ({cc_decorator}): {Titulo curto} — [{SEVERIDADE}]

**Spec:** {spec_name}
**Dimensao:** {Dimensao (#N)}
{campos_especificos_da_spec}
**Observacao:** {descricao factual}
**Impacto:** {consequencia se nao corrigido}
**Sugestao:** {em forma de pergunta}
**Alteracao sugerida:** {quando fix e simples — bloco de codigo}

---

### 5. Reconhecimentos

{Obrigatorio — minimo 1 praise: por spec que retornou positivos. Se nenhuma spec retornou positivos genuinos: incluir pelo menos 1 reconhecimento geral de aderencia ao padrao.}

{Para cada reconhecimento:}

##### praise: {Titulo curto}

**Spec:** {spec_name}
**Dimensao:** {Dimensao (#N)}
**Arquivo:** `{path/to/file.ts}:{linha}`
**Observacao:** {factual — o que o autor fez bem e por que agrega valor}

---

### 6. Resumo Operacional

**Total de findings:** {N} (apos dedup)
**Findings removidos por dedup mecanico:** {M_mec} | **dedup semantico:** {M_sem}
**Contradicoes resolvidas pela matriz:** {A}
**Contradicoes resolvidas por precedente:** {B}
**Contradicoes escaladas ao utilizador:** {C}
**Specs sem findings:** {lista ou "nenhuma"}
**Specs que falharam:** {lista com motivo, ou "nenhuma"}

**Consumo desta execucao:**
- **Pack:** {pack_tokens} tokens estimados ({N arquivos} no escopo)
- **Degradacoes aplicadas:** {budget_actions ou "nenhuma"}
- **Leituras excepcionais:** {total_reads} ({detalhe por agent ou "nenhuma"})
- **Falhas saga (escrita):** {lista ou "nenhuma"}

### 6.1 Indicador de qualidade da review

Proxy inverso da confianca na cobertura: total de limitacoes declaradas por agent (RN-14).

| Agent | Limitacoes | Detalhe |
|---|---|---|
| {spec_name} | {count} | {file: reason resumido, ou "nenhuma"} |

{Repetir por agent. Agents failed: "-"}

### 7. Metricas por Agent

| Agent | Modelo | Ficheiros | Findings | Confidence | Limitacoes |
|-------|--------|-----------|----------|------------|------------|
| {spec_name} | {model} | {files_evaluated}/{files_in_scope} | {findings_count} | {confidence_self_assessment} | {limitations_noted ou "nenhuma"} |

{Repetir para cada agent. Agents que falharam aparecem com "-" nos campos de metricas.}

**Nota:** estas metricas sao persistidas no saga como note tipo `metrics` (titulo `metrics:review-summary`) no projecto `review:{repo}:{timestamp}`. Nao sao deletadas no cleanup — acumulam historico para analise de tendencias e adequacao de modelo.
```

---

## Campos especificos por spec

O campo `{campos_especificos_da_spec}` varia conforme a spec de origem do finding:

### reviewer-security

```
**CWE:** {CWE-XXX} ({nome curto})
**OWASP:** {A0X:2025}
```

### reviewer-architecture

```
**Padrao violado:** {SOLID/DIP, Hexagonal Layer Boundary, NestJS Module Encapsulation, etc.}
```

### reviewer-clean-code

```
**Ref:** {Clean Code cap X / Google TS Style Guide secao Y / Convencao do projeto}
```

### reviewer-homogeneity

```
**Baseline:** {o que o projeto faz} (confidence: {pct}%)
**Encontrado:** {o que o codigo novo faz}
```

### reviewer-observability

```
**Sinal:** {Log | Trace | Metric | Cross-signal}
```

### reviewer-performance

```
**Recurso:** {CPU | Memory | I/O | Query | Network}
```

### reviewer-testing

```
**Tipo de teste:** {Unit | E2E | Integration | Contract}
```

### reviewer-ethics

```
**Lei:** {LGPD Art. X / Marco Civil Art. Y / Lei 9.609 Art. Z / EU AI Act Art. W}
**Risco:** {Sancao administrativa | Dano moral | Responsabilidade civil | Risco reputacional}
```

### reviewer-qa

Sem campos adicionais — usa apenas o formato base (observacao, impacto, sugestao).

---

## Regras do report

1. **Findings agrupados por arquivo**, nao por spec — o dev corrige arquivo por arquivo
2. **Ordenacao dentro do arquivo:** severidade descendente (Blocker primeiro)
3. **Ordenacao de arquivos:** quantidade de Blocker+Critical descendente (pior primeiro)
4. **Alteracao sugerida:** incluir quando o fix e simples e obvio; omitir quando exige decisao de design
5. **Secao 5 (Reconhecimentos):** obrigatoria com minimo 1 `praise:` — deve ser genuino e factual; se nao ha ponto notavel especifico, reconhecer aderencia geral ao padrao do projeto
6. **Secao 3 (Contradicoes):** incluir mesmo quando todas foram resolvidas pela matriz — transparencia sobre onde specs divergiram
7. **Tom CNV:** sugestoes como perguntas, observacoes factuais, sem julgamento

---

## Responsabilidade de output

O multi-spec-review retorna o report consolidado. A decisao de como apresentar (chat, PR comments, ficheiro) e responsabilidade do chamador:

- **Chamado diretamente pelo utilizador:** report apresentado no chat
- **Chamado pela skill `expert-pull-request`:** a skill chamadora recebe o report e publica findings na PR via MCP GitHub
- **Chamado pela skill `scrapforge-forge`:** report usado como input para validacao pos-implementacao

O multi-spec-review NAO publica na PR, NAO escreve ficheiros, NAO faz commit. Apenas produz o report. Sem publicacao em PR.
