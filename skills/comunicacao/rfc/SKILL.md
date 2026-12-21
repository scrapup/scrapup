---
name: rfc
description: Padrão de redacção para issues do tipo RFC (Request for Comments) e Enhancement em repositórios GitHub. Adapta o filtro OSNP da skill /scrapforge:cnv para issues — omitindo Sentimento e adicionando Proposta e Critérios de aceitação. Define tom sugestivo e nomenclatura consistente. Use quando criar issues, redigir propostas de melhoria, documentar RFCs, padronizar issues existentes, ou qualquer solicitação que envolva escrita de issues técnicas para discussão em equipe.
user-invocable: true
metadata:
  obsidian_identifier: scrapforge:rfc
---

# RFC — Padrão de Redacção para Issues

Ao redigir uma issue técnica (RFC, Enhancement, Refactor, Docs, Perf) em repositório GitHub, estruture o body segundo este padrão e aplique o filtro OSNP da skill /scrapforge:cnv adaptado a issues — omita Sentimento (degradação graciosa em contexto puramente técnico) e adicione as secções de Proposta e Critérios de aceitação.

## Escopo

| Esta skill governa | Esta skill NÃO faz |
|--------------------|---------------------|
| Estrutura e tom de issues GitHub | Validação de código (→ /scrapforge:multi-spec-review, `reviewer-*`) |
| Nomenclatura consistente de secções | Execução de tarefas (→ /scrapforge:scrapforge-forge) |
| Adaptação OSNP para RFCs técnicas | Tom de PRs e code review (→ /scrapforge:expert-pull-request) |
| Formulação de propostas como sugestões | Comunicação Slack/email (→ /scrapforge:expert-slack, /scrapforge:cnv) |

---

## Idioma

Toda issue redigida por esta skill deve ser escrita em **Português do Brasil (PT-BR)**.

| Regra | Detalhe |
|-------|---------|
| **Idioma padrão** | Português do Brasil (PT-BR) para título, body e comentários de issues |
| **Termos técnicos em inglês** | Manter em inglês: endpoint, deploy, stage, commit, push, branch, merge, cache, middleware, DTO, pipeline, build, hook, draft, thread, sprint, backlog |

Termos técnicos consagrados em inglês **não** devem ser traduzidos — usar a forma original sem itálico nem aspas (ex.: "o endpoint de healthcheck", "o pipeline de CI falhou no step de build").

---

## Princípio central

**Issues são convites à discussão, não decisões unilaterais.** Toda proposta é formulada como sugestão aberta — o autor convida feedback, não impõe soluções.

### Abstenção por input insuficiente

Se faltar informação para preencher uma secção **obrigatória** (Observação, Necessidade, Proposta, Critérios de aceitação, Pedido), **perguntar ao utilizador antes de redigir** — nunca preencher com conteúdo inferido, suposto ou inventado. Conteúdo fabricado para completar uma secção é falha, não degradação graciosa. A omissão de Sentimento é a única simplificação permitida por padrão.

---

## Template — Secções standard

Toda issue RFC/Enhancement segue esta estrutura. Secções marcadas como opcionais são incluídas quando aplicável.

### Observação (obrigatória)

Descrição factual do estado actual. Sem julgamento, sem "problema". O que uma câmera registaria.

- Descrever o comportamento actual, não o desejado
- Referenciar ficheiros, linhas, configs com precisão
- Tabelas comparativas quando houver inconsistências entre módulos
- Inventários quando a issue cobre múltiplos pontos

**Tom:** "Atualmente o serviço não possui...", "Identificamos dois comportamentos que..."

### Necessidade (obrigatória)

Por que isto importa. Motivação explícita ligada a uma necessidade da equipe ou do serviço.

| Necessidade | Exemplo |
|-------------|---------|
| Estabilidade | "Para garantir que o Kubernetes consiga distinguir pods saudáveis..." |
| Consistência | "Para manter a previsibilidade dos cron jobs à medida que o serviço evolui..." |
| Manutenibilidade | "Para facilitar o onboarding de novos membros e o troubleshooting..." |
| Observabilidade | "Para reduzir o boilerplate de tracing e eliminar inconsistências..." |
| Custos | "Para manter a previsibilidade de custos no BigQuery..." |

**Regra:** nunca inventar necessidade artificial para preencher a secção. Se a motivação é óbvia pelo contexto, uma frase basta.

### Proposta (obrigatória)

Sugestão técnica formulada como pergunta ou opção aberta. Conteúdo técnico completo (código, diagramas, tabelas), mas tom de convite.

**Verbos de sugestão (usar):**
- "O que acham de..."
- "Uma abordagem possível seria..."
- "Seria útil considerar..."
- "Que tal..."
- "Faria sentido..."

**Verbos directivos (evitar):**
- "Substituir X por Y"
- "Migrar todos os usos de..."
- "Criar um erro base..."
- "Adicionar X ao projecto"

Quando a issue tem múltiplas opções de design, apresentar como opções nomeadas (Opção A, Opção B) com vantagens e considerações — sem recomendar uma como "a melhor".

### Considerações e trade-offs (opcional)

Riscos, limitações, alternativas descartadas e porquê. Inclui:
- Risco de regressão
- Limitações conhecidas (ex.: "overlap protection é process-local")
- Alternativas avaliadas e descartadas com justificativa

### Critérios de aceitação (obrigatória)

Checklist concreto do que "feito" significa. Sempre com este nome — nunca "Checklist", "Critérios de aceite" ou variações.

```markdown
## Critérios de aceitação

- [ ] Item concreto e verificável
- [ ] Outro item concreto
- [ ] Testes
```

### Pedido (obrigatória)

Exactamente 1 acção concreta solicitada à equipe. Formulado como pedido CNV — aceita "não". Issues multi-passo descrevem a sequência em "Ordem sugerida de execução" (secção opcional); o Pedido permanece único — a acção que a equipe deve tomar agora (ex.: dar feedback, priorizar, decidir entre opções), não a lista de passos da execução.

| Tipo de pedido | Exemplo |
|----------------|---------|
| Feedback sobre abordagem | "Gostaríamos de feedback sobre a abordagem X antes de avançar." |
| Decisão entre opções | "Precisamos de alinhamento sobre a Opção A vs B." |
| Priorização | "Se a equipe concordar, pode ser priorizado num próximo ciclo." |
| Validação de design | "Seria útil validar se a abordagem de herança é preferível a composição." |

---

## Secções opcionais

Incluir quando aplicável, sempre com estes nomes exactos:

| Secção | Quando usar |
|--------|-------------|
| **Ficheiros impactados** | Quando a alteração toca ficheiros específicos (tabela: ficheiro + alteração) |
| **Dependências** | Quando há relação com outras issues |
| **Ordem sugerida de execução** | Quando a issue tem múltiplos passos sequenciais |
| **Referências** | Links para PRs, comentários de review, docs externos |
| **Contexto técnico** | Detalhes de implementação que complementam a proposta |
| **Pontos positivos identificados** | Reconhecimento factual do que já funciona (sem praise artificial) |

---

## Regras de tom

| Regra | Detalhe |
|-------|---------|
| **Sugestivo, não directivo** | Formular acções como perguntas ou propostas abertas |
| **Factual e directo** | Profundidade técnica intacta, sem rodeios |
| **Sem bajulação** | Sem "excelente oportunidade", sem elogios artificiais |
| **RFC explícita** | A issue é um convite à discussão, não uma decisão tomada |
| **Identidade Girafa** | Seguir a skill /scrapforge:cnv — observar fatos, expressar necessidades, formular pedidos |

### Anti-padrões específicos de issues

| Evitar | Preferir |
|--------|----------|
| "Substituir X por Y" | "O que acham de substituir X por Y?" |
| "Este código está confuso" | "Neste trecho há três abordagens diferentes para tracing" |
| "Problema 1: ..." | "Observação: ..." (descrever, não rotular como problema) |
| "Checklist" ou "Critérios de aceite" | "Critérios de aceitação" (nomenclatura única) |
| "Ficheiros afectados" ou "Locais afectados" | "Ficheiros impactados" (nomenclatura única) |
| "Risco de regressão" ou "Risco" | "Considerações e trade-offs" (nomenclatura única) |

---

## Operação no GitHub

Esta skill governa **a estrutura e o tom do body**. A operação no GitHub (criar, editar, comentar issue) é sempre **delegada ao command /scrapforge:github** (MCP server `mcp-github`, fonte única de canal do ecossistema). Não usar `gh` CLI nem chamadas HTTP directas.

| Operação | Tool MCP (via /scrapforge:github) | Parâmetros principais |
|----------|-----------------------------------|------------------------|
| Criar issue | `issue_write` | owner, repo, title (`tipo: Título descritivo`), body, labels |
| Editar issue existente | `issue_write` | owner, repo, issue_number, body |
| Comentar em issue | `add_issue_comment` | owner, repo, issue_number, body |

O body redigido segundo o template é passado directamente no parâmetro `body` da tool — sem ficheiro temporário nem `--body-file`.

### Limitações conhecidas

- **Body extenso** — GitHub limita o body a ~65535 caracteres. Verificar o tamanho antes de submeter; fatiar em issue + comentário (`add_issue_comment`) quando exceder.
- **Repo sem permissão de escrita** — a tool falha com 403. Reportar ao utilizador; não tentar canal alternativo.
- **owner/repo ou issue_number ausentes** — não inferir. Perguntar ao utilizador antes de invocar a tool.

---

## Dependências

| Skill | Quando |
|-------|--------|
| /scrapforge:cnv | Sempre — filosofia OSNP, identidade Girafa, checklist de validação |
| /scrapforge:perfil-destinatario | Adaptação ao destinatário (devs, tech manager, PM) |

---

## Exemplo end-to-end

Issue completa (tipo Enhancement), do título ao Pedido:

```markdown
chore: Padronizar healthcheck dos serviços de Revenue

## Observação

Atualmente três dos cinco serviços de Revenue (billing, invoicing, payments)
não expõem endpoint de healthcheck. O Kubernetes usa apenas o TCP probe na
porta da aplicação para os três.

## Necessidade

Para garantir que o Kubernetes consiga distinguir pods saudáveis de pods que
respondem na porta mas estão com dependências degradadas (DB, broker).

## Proposta

O que acham de adicionar um endpoint `GET /health` que verifica DB e conexão
com o RabbitMQ, retornando 503 quando alguma dependência está indisponível?
Uma abordagem possível seria reaproveitar o módulo de health já presente em
`subscriptions`.

## Considerações e trade-offs

- Risco de regressão: o readiness probe passa a depender do DB; um DB lento
  derrubaria pods saudáveis. Mitigável com timeout generoso no probe.

## Critérios de aceitação

- [ ] `GET /health` presente nos três serviços
- [ ] Probe do Kubernetes apontando para `/health`
- [ ] Testes do endpoint cobrindo dependência indisponível

## Pedido

Gostaríamos de feedback sobre a abordagem de reaproveitar o módulo de
`subscriptions` antes de avançar.
```

---

## Checklist de validação (pré-publicação)

Antes de publicar ou editar uma issue, verificar:

1. **Observação** descreve fatos puros, sem julgamento ou rótulo
2. **Necessidade** explícita e ligada a uma necessidade real (não artificial)
3. **Proposta** formulada como sugestão (verbos de pergunta, não imperativos)
4. **Critérios de aceitação** concretos e verificáveis
5. **Pedido** claro, concreto, que aceita "não"
6. **Nomenclatura** consistente (secções com nomes exactos do template)
7. **Tom** factual, profissional, sem bajulação nem directividade
8. **Sem conteúdo inferido** — nenhuma secção obrigatória preenchida com suposição; lacuna de input foi perguntada ao utilizador, não fabricada
9. **Operação** via /scrapforge:github (`issue_write`/`add_issue_comment`); owner/repo/issue_number confirmados, não inferidos
