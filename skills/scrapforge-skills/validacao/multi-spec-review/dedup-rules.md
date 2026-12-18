# Regras de Deduplicacao e Resolucao de Contradicoes

Referencia operacional para a Layer 3 (Consolidacao). Cobre tres cenarios: sobreposicao, complementaridade e contradicao.

---

## 1. Sobreposicao (mesmo problema, specs diferentes)

Quando dois findings apontam para o mesmo `arquivo:linha` descrevendo o **mesmo problema**, manter o finding da spec mais especializada e descartar o generalista.

### Tabela de prioridade

| Finding generalista (remover) | Finding especialista (manter) |
|-------------------------------|-------------------------------|
| reviewer-qa D5 (Security) | reviewer-security (qualquer dimensao) |
| reviewer-qa D6 (Performance) | reviewer-performance (qualquer dimensao) |
| reviewer-qa D8 (Observability) | reviewer-observability (qualquer dimensao) |
| reviewer-qa D10 (Legacy Consistency) | reviewer-homogeneity (qualquer dimensao) |
| reviewer-clean-code D10 (Legacy Consistency) | reviewer-homogeneity (qualquer dimensao) |
| reviewer-architecture D7 (Architectural Consistency) | reviewer-homogeneity (qualquer dimensao) |
| reviewer-qa D4 (Testability) | reviewer-testing (qualquer dimensao) |
| reviewer-qa D5 (Security) com componente LGPD/privacidade | reviewer-ethics (quando o finding e de compliance legal, nao de vulnerabilidade tecnica) |
| reviewer-security D7 (Data Protection) com componente de direito do titular | reviewer-ethics (quando o finding e de direito do titular ou base legal, nao de masking tecnico) |

### Como identificar sobreposicao

Dois findings sao sobreposicao se:
1. Apontam para o mesmo `arquivo:linha` (tolerancia: +/- 3 linhas)
2. Descrevem o mesmo defeito (mesma observacao factual, mesmo impacto)
3. A sugestao vai na mesma direcao (ambos dizem "corrigir X")

### Como identificar complementaridade (NAO deduplicar)

Dois findings para o mesmo trecho sao complementares se:
1. Descrevem problemas **diferentes** (ex: security issue E performance issue no mesmo trecho)
2. As sugestoes nao se contradizem (aplicar ambas e possivel)
3. Cada finding adiciona valor unico ao report

Findings complementares coexistem no report — ambos aparecem sob o mesmo arquivo.

---

## 2. Contradicao (sugestoes opostas para o mesmo trecho)

Contradicao: dois findings para o mesmo trecho onde a sugestao de um **contradiz** a do outro. Aplicar ambas e impossivel ou incoerente.

### Hierarquia de autoridade por tier

```
Tier 1 (Safety)       : reviewer-security
Tier 2 (Correctness)  : reviewer-qa, reviewer-ethics
Tier 3 (Sustainability): reviewer-performance, reviewer-architecture, reviewer-observability
Tier 4 (Quality)      : reviewer-testing, reviewer-clean-code
Tier 5 (Alignment)    : reviewer-homogeneity
```

**Regra geral:** Tier mais alto vence. Dentro do mesmo tier: severidade mais alta vence.

### Matriz pairwise de contradicoes conhecidas

| # | Spec A | Spec B | Exemplo | Resolucao |
|---|--------|--------|---------|-----------|
| 1 | reviewer-security | reviewer-homogeneity | "Token hardcoded e padrao do projeto" vs "Remover, usar env var" | **security vence** — padrao inseguro nao e padrao valido |
| 2 | reviewer-security | reviewer-performance | "Rate limiting adiciona latencia" vs "Rate limiting necessario em auth" | **security vence** — seguranca nao e negociavel por performance |
| 3 | reviewer-security | reviewer-clean-code | "Funcao de crypto longa e complexa" vs "Dividir em funcoes menores" | **security vence** — coesao de codigo critico de seguranca prevalece |
| 4 | reviewer-security | reviewer-observability | "Logar contexto completo para debug" vs "PII nunca em logs" | **security vence** — masking obrigatorio, logar apenas dados nao-sensiveis |
| 5 | reviewer-qa | reviewer-homogeneity | "Projeto usa catch generico" vs "Tratar cada erro especificamente" | **qa vence** — correctness nao cede a convencao |
| 6 | reviewer-qa | reviewer-clean-code | "Funcao longa com todos os edge cases" vs "Dividir para legibilidade" | **qa vence** no comportamento; clean-code complementa na forma (extrair sem mudar logica) |
| 7 | reviewer-performance | reviewer-homogeneity | "Projeto usa SELECT * em todo repo" vs "Usar projecao seletiva" | **performance vence** para Blocker/Critical; **homogeneity vence** para Minor (otimizacao marginal) |
| 8 | reviewer-performance | reviewer-observability | "Logging detalhado em hot path causa overhead" vs "Operacao critica precisa de log" | **observability vence** se operacao e critica; ajustar via sampling, nao remover instrumentacao |
| 9 | reviewer-architecture | reviewer-homogeneity | "Projeto usa raw SQL" vs "Usar repository pattern" | **homogeneity vence** em legado (consistencia > modernizacao); **architecture vence** em greenfield ou com Strangler Fig documentado |
| 10 | reviewer-architecture | reviewer-testing | "Singleton e correto aqui" vs "Preciso de request-scope para mock" | **architecture vence** — teste deve adaptar-se ao design, nao o inverso (usar DI override) |
| 11 | reviewer-clean-code | reviewer-homogeneity | "Style guide diz single quotes" vs "Projeto usa double quotes" | **homogeneity vence** — convencao do projeto prevalece sobre style guide generico |
| 12 | reviewer-observability | reviewer-clean-code | "Codigo de logging e verboso" vs "Simplificar" | **observability vence** — extrair helpers de logging e valido, remover logging nao e |
| 13 | reviewer-testing | reviewer-clean-code | "Teste com 50 linhas de setup" vs "Funcoes curtas" | **testing vence** — clareza do cenario de teste prevalece; pode extrair para factory/fixture |
| 14 | reviewer-ethics | reviewer-performance | "Logar todos os eventos de consentimento" vs "Logging overhead em hot path" | **ethics vence** — registro de consentimento e obrigacao legal (LGPD Art. 8-§1), performance se ajusta via batching/async |
| 15 | reviewer-ethics | reviewer-homogeneity | "Projeto nao tem mecanismo de consent" vs "Adicionar consent check" | **ethics vence** — conformidade legal nao cede a convencao do legado; ausencia de consent nao e padrao valido |
| 16 | reviewer-ethics | reviewer-observability | "Logar contexto completo do utilizador para troubleshooting" vs "Data minimization em telemetria" | **ethics vence** — minimizacao de dados pessoais em sinais de telemetria; logar apenas dados nao-pessoais ou mascarados |
| 17 | reviewer-ethics | reviewer-clean-code | "Consent checks e validacoes LGPD adicionam complexidade" vs "Simplificar funcao" | **ethics vence** — compliance nao e complexidade opcional; extrair para middleware/decorator e valido, remover nao e |
| 18 | reviewer-ethics | reviewer-architecture | "Adicionar camada LGPD/privacidade" vs "Manter arquitetura simples" | Tipicamente **complementares** (a camada melhora a arquitetura); se contradicao real: **ethics vence** (compliance > simplicidade arquitetural) |
| 19 | reviewer-security | reviewer-ethics | "Reter logs de seguranca por 5 anos" vs "Minimizar retencao de dados pessoais" | **Condicional:** se logs contem dados pessoais, masking + retencao minima exigida por regulamentacao; se nao contem PII, security prevalece. Empate no mesmo tier → severidade mais alta vence |

### Resolucoes condicionais

As resolucoes #7, #8, #9 e #19 da matriz sao **condicionais** — dependem de contexto (severidade, criticidade da operacao, legacy vs greenfield). Se a condicao nao pode ser determinada pelo agente com certeza: **tratar como nao-resolvida pela matriz** → prosseguir para regra geral de tiers → precedentes → escalacao ao utilizador. Nunca assumir a condicao como verdadeira ou falsa sem evidencia.

### Como identificar contradicao

Dois findings sao contradicao se:
1. Apontam para o mesmo `arquivo:linha` (tolerancia: +/- 5 linhas)
2. As sugestoes sao **mutuamente exclusivas** (aplicar uma invalida a outra)
3. Exemplo: spec A diz "adicionar X", spec B diz "remover X" ou "nao adicionar X"

### Quando nenhum par da matriz se aplica

Se a contradicao envolve specs nao listadas na matriz acima, aplicar a regra geral de tiers. Se as specs estao no mesmo tier com mesma severidade e nenhum padrao e obvio: **escalar ao utilizador**.

### Contradicao envolvendo 3+ specs no mesmo trecho

Quando tres ou mais specs emitem findings mutuamente exclusivos para o mesmo `arquivo:linha`:

1. **Decompor em pares:** gerar todas as combinacoes pairwise (ex: 3 specs = 3 pares, 4 specs = 6 pares)
2. **Resolver cada par** seguindo o fluxo da secao 3 (matriz → tiers → precedentes → escalar)
3. **Ordem de resolucao:** resolver primeiro pares que envolvem tiers mais altos (ex: security vs X antes de clean-code vs Y)
4. **Propagacao:** quando um par e resolvido e o finding descartado era parte de outro par pendente, esse par e eliminado automaticamente (o finding ja nao existe)
5. **Resultado:** apos resolver todos os pares, restam apenas findings nao-descartados — estes coexistem no report

Exemplo: security, performance e homogeneity contradizem-se na linha 42.
- Par 1: security vs performance → security vence (Tier 1 > Tier 3). Finding performance descartado.
- Par 2: security vs homogeneity → security vence (Tier 1 > Tier 5). Finding homogeneity descartado.
- Par 3: performance vs homogeneity → eliminado (ambos ja descartados).
- Resultado: apenas finding security permanece.

---

## 3. Fluxo de resolucao de contradicoes

```
1. Detectar contradicao (mesmo arquivo:linha, sugestoes mutuamente exclusivas)
2. Verificar na matriz pairwise (secao 2)
   - Se encontrado: aplicar resolucao automatica
   - Se nao encontrado: ir para 3
3. Aplicar regra geral de tiers
   - Se tiers diferentes: tier mais alto vence
   - Se mesmo tier, severidades diferentes: severidade mais alta vence
   - Se empate total: ir para 4
4. Consultar precedentes no mcp-saga
   - note_search no projeto contradiction-precedents:{repo}
   - Se precedente existe para mesmo padrao: aplicar automaticamente
   - Se nao existe: ir para 5
5. Escalar ao utilizador via AskUserQuestion
   - Apresentar: arquivo, linha, sugestao de cada spec, consequencias de cada opcao
   - Opcoes: Seguir Spec A / Seguir Spec B / Manter ambos (trade-off aceito)
   - PAUSAR ate resposta
6. Apos resposta do utilizador:
   a. Persistir decisao no saga (contradiction-precedents:{repo})
   b. Gerar recomendacao de comentario/JSDoc preventivo
   c. Aplicar ao report
```

---

## 4. Persistencia de precedentes

### Projeto saga

```
Nome: contradiction-precedents:{repo}
Tags: ["multi-spec-review", "precedents", "{repo}"]
```

Criado uma unica vez por repositorio. NUNCA arquivado.

### Formato da note

```
Titulo: [PRECEDENT] {spec_a} vs {spec_b}: {padrao}
Tipo: decision
Tags: [{spec_a}, {spec_b}, {padrao_curto}]

Conteudo:
  Repo: {repo}
  Specs: {spec_a} vs {spec_b}
  Padrao: {descricao generica do tipo de contradicao}
  Decisao: {spec vencedora ou trade-off}
  Justificativa: {motivo do utilizador}
  Contexto original: {arquivo onde ocorreu pela primeira vez}
  Data: {timestamp}
```

### Consulta

Executar **duas queries** para cobrir ambas as ordens do par de specs:

```
note_search: { project_id: {id_do_projeto}, query: "{spec_a} {spec_b}" }
note_search: { project_id: {id_do_projeto}, query: "{spec_b} {spec_a}" }
```

Usar o primeiro resultado encontrado em qualquer das duas queries. Se ambas retornam resultados, usar o mais recente (campo Data).

Match valido: mesmas specs (em qualquer ordem) E mesmo tipo de padrao. Se o padrao e diferente (mesmas specs mas trade-off distinto), escalar normalmente.

### Isolamento por repositorio

Cada repositorio tem seu proprio projeto de precedentes. A mesma contradicao pode ter resolucoes diferentes entre repos — o que e aceitavel num legado pode nao ser noutro greenfield.

---

## 5. Regras de merge de severidade

Quando o mesmo finding existe em duas specs com severidades diferentes:
- Manter a **severidade mais alta**
- Exemplo: reviewer-qa classifica como Major, reviewer-security classifica como Blocker → Blocker prevalece

Quando dois findings complementares para o mesmo trecho:
- Cada um mantem sua severidade original
- Ambos aparecem no report
- A decisao go/no-go considera a severidade de ambos
