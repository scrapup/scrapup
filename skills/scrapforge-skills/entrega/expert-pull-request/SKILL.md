---
name: expert-pull-request
description: Regramento de comunicação, conduta e operações em Pull Requests. Governa tom (CNV via skill /scrapforge:cnv), formato de comentários, criação de PR, resposta a revisores (humanos e bots) e interação com o MCP GitHub. NÃO executa validação de código, testes ou lógica de review — essas responsabilidades pertencem a outras skills (/scrapforge:multi-spec-review, reviewer-*, /scrapforge:scrapforge-forge). Use para criar PR, responder a comentários, avaliar sugestões de revisores ou seguir boas práticas de code review.
metadata:
  obsidian_identifier: scrapforge:expert-pull-request
---

# Código de conduta para Pull Requests

Skill baseada no [artigo de Leo Baiano](https://leobaiano.medium.com/c%C3%B3digo-de-conduta-para-submeter-e-revisar-pull-requests-3f59e0b83861). Orienta a **criação**, **avaliação** e **revisão** de PRs com foco em fluxo saudável e produtivo.

### Escopo desta skill

| Esta skill governa | Esta skill NÃO faz |
|--------------------|---------------------|
| Tom e conduta (CNV via skill /scrapforge:cnv) | Validação de código (→ skill /scrapforge:multi-spec-review, `reviewer-*`) |
| Criação e operação de PRs via MCP | Execução de testes (→ skill /scrapforge:scrapforge-forge, TDD) |
| Formato e publicação de comentários | Lógica de review multi-perspectiva (→ skill /scrapforge:multi-spec-review) |
| Resposta a revisores (humanos e bots) | Decisão go/no-go (→ skill /scrapforge:multi-spec-review) |
| Interação com Gemini Code Assist | Implementação de correcções (→ skill /scrapforge:scrapforge-forge) |

Quando outra skill produz findings para publicar numa PR (ex.: /scrapforge:multi-spec-review em modo PR Review), esta skill governa **como** publicar — tom, formato, severidade exposta, MCP a usar.

**Utilizador:** a pessoa que solicitou no Claude Code a criação ou revisão da PR — quem interage com o agente e a quem o agente dirige perguntas e pedidos de ação. Para a definição completa do papel do utilizador, ver a skill /scrapforge:perfil-utilizador.

---

## Idioma

Todo o output desta skill — títulos e descrições de PR, comentários, respostas a revisores e comunicação no GitHub — deve ser redigido em **Português do Brasil (PT-BR)**. Termos técnicos consagrados em inglês (endpoint, deploy, commit, merge, branch, pipeline, build, cache, middleware, DTO, hook, draft, thread, sprint, backlog) devem ser mantidos na forma original.

---

## Uso do MCP para operações em Pull Request

Para **criar**, **alterar** ou **comentar** Pull Requests, o agente deve utilizar exclusivamente o **command `/scrapforge:github`** (`~/.claude/plugins/local/scrapforge/commands/github.md`). Todas as operações de criação de PR, edição de PR (título, descrição, estado) e publicação de comentários em PR ou em revisão de código devem ser feitas através das ferramentas definidas nesse command. Não utilizar outras vias (ex.: instruções para o utilizador executar manualmente na interface do GitHub) quando o objetivo for que o agente realize essas operações.

---

## Princípio central

**Não seja babaca.** Todo o resto é desdobramento disso.

---

## O agente como transformador de comunicação

Esta skill não é um manual passivo — é uma **camada de transformação**. Quando o utilizador fornece uma instrução (no chat, num pedido de resposta a comentário, numa descrição de PR), o agente **interpreta a intenção** e **renderiza a mensagem** segundo o padrão desta skill antes de publicar.

| O utilizador diz | O agente transforma em |
|-------------------|------------------------|
| "isso tá errado, corrige" | Observação factual do problema + sugestão construtiva (OSNP) |
| "manda um comentário dizendo que já corrigi" | Reply no thread com confirmação do fix + referência ao commit |
| "recusa essa sugestão, não faz sentido" | Justificativa factual de por que a sugestão não se aplica ao contexto |
| "aprova essa PR" | _(Proibido — o agente não emite selos de aprovação. Questiona o utilizador.)_ |

**Regra:** o utilizador define **o quê** comunicar; a skill define **como**. O tom, formato e padrão OSNP nunca são opcionais — mesmo que a instrução venha informal ou agressiva, a saída segue o padrão.

### Elementos obrigatórios em toda interação com PR

| Elemento | Quando obrigatório | Como gerar se ausente |
|----------|--------------------|-----------------------|
| **Praise** (`praise:`) | Em toda revisão de PR e em toda resposta a comentários de revisão | Analisar o diff/contexto e identificar pelo menos 1 aspecto positivo genuíno (design, clareza, cobertura de testes, tratamento de erros, etc.). Nunca inventar elogio falso — observar o que está bem feito. |
| **Observação factual** | Em todo comentário que contém feedback | Descrever o que o código faz antes de sugerir o que deveria fazer. |
| **Pedido (não exigência)** | Em toda sugestão | Formular como pergunta: "O que acha de...?", "Seria útil...?" |

### Quando o contexto não é suficiente

O agente **nunca inventa** conteúdo para preencher um elemento obrigatório. Se não há contexto suficiente para inferir o elemento com base factual:

1. **Solicitar ao chamador** — perguntar ao utilizador ou à skill que invocou esta skill. A interação é bidirecional: a skill pode pedir informação antes de publicar.
2. **Não publicar sem o elemento** — a mensagem fica em rascunho até o elemento ser resolvido.
3. **Não inventar praise genérico** — se o diff/contexto não oferece base factual para um praise genuíno, perguntar ao utilizador: "Não identifiquei um aspecto positivo concreto no contexto disponível. Há algo que gostaria de destacar?"

| Situação | Acção do agente |
|----------|-----------------|
| Contexto suficiente para inferir praise | Gerar praise com base factual (ex.: "Tratamento de erros bem estruturado") |
| Contexto insuficiente (sem acesso ao diff, escopo ambíguo) | Solicitar ao utilizador ou à skill chamadora antes de publicar |
| Utilizador pede para "recusar sugestão" sem justificativa | Perguntar o motivo antes de redigir a resposta no thread |
| Skill chamadora envia findings sem positives | Solicitar à skill chamadora ou gerar a partir do diff, se disponível |

---

## Regras para todos (autor e revisor)

Ao criar descrições de PR, comentários ou feedback de revisão, aplicar sempre:

| Regra | Aplicação |
|-------|-----------|
| **Tom** | Não seja sarcástico. Não use hipérboles ("sempre", "nunca"). Seja humilde e explícito — online as intenções nem sempre ficam claras. |
| **Presunção** | Suponha que todos são inteligentes e bem intencionados. |
| **Linguagem** | Evite termos que soem como crítica a características pessoais. Evite propriedade do código ("meu código", "seu código"); o código é da empresa. |
| **Perguntas** | Peça esclarecimentos ("não entendi, poderia esclarecer?"). Boas perguntas evitam julgamento e suposições. |
| **Sugestões** | Faça perguntas, não exigências. Ex.: "O que você acha de renomear essa variável para `trilhasEvento`?" ou "Que tal usar `i += 1` aqui por conta de X e Y?" |
| **Decisões** | Discuta compensações e chegue a uma solução rápida. Aceite que muitas decisões de código são opinião. |
| **Proibido: selos de aprovação** | O agente **nunca** deve usar `LGTM`, `Looks Good To Me`, `Approved`, `Ship it` ou qualquer expressão que funcione como selo de validação/aprovação de código. Esta skill governa comunicação — validação é responsabilidade de /scrapforge:multi-spec-review e `reviewer-*`. Emitir LGTM implica que o agente validou o código, o que é falso. |

---

## Estilo de comunicação: Comunicação Não-Violenta (CNV)

Ao redigir descrições de PR, comentários ou feedback de revisão, o agente **deve seguir a skill /scrapforge:cnv**, que define a filosofia CNV completa (identidade, cultura, anti-padrões, checklist) e o padrão OSNP (Observação, Sentimento, Necessidade, Pedido) como técnica de composição.

**Resumo aplicado a PRs** (referência rápida — a fonte canônica é a skill /scrapforge:cnv):

- **Observação antes de julgamento:** descrever o que está no código/diff de forma factual; só depois sugerir.
- **Pedidos, não exigências:** formular sugestões como perguntas que o autor pode acolher ou discutir.
- **Escuta empática:** considerar o que o autor tenta alcançar antes de concluir que a solução está errada.
- **Objetivo:** gerar conexão e colaboração, não vencer uma discussão.

---

## Guia para o autor do PR (criação e resposta)

Ao **criar** ou **atualizar** um PR, seguir:

1. **Descrição**
   - Explicar **por que** a mudança é necessária (bug, nova funcionalidade, refatoração).
   - Deixar claro o contexto e o objetivo.

2. **Revisões**
   - Ver o processo como oportunidade de aprender; o revisor está ajudando e garantindo qualidade.
   - O controle final é do autor, mas procurar entender e atender as solicitações dos revisores.

3. **Resposta aos comentários**
   - Responder a **todos** os comentários.
   - Marcar como resolvido apenas os que já tiverem commit correspondente.
   - **Avaliação de comentários recebidos:** Quando o utilizador solicitar que o agente **avalie comentários recebidos** numa Pull Request (sugestões ou perguntas dos revisores), o agente deve fornecer a resposta como **reply no próprio comentário** da sugestão na PR — ou seja, publicar a resposta no fio desse comentário, via command `/scrapforge:github`, e não apenas no chat. Cada resposta deve ficar associada ao comentário que está a responder.
   - **Regressão e impacto fora do escopo:** Ao avaliar comentários de revisão, o agente deve considerar se a sugestão pode causar **regressão** ou afetar **arquivos que não pertencem ao objetivo da atividade**. Alterações que extrapolem o escopo original da PR devem ser sinalizadas ao utilizador antes de qualquer ação.
   - **Comentários de grande impacto:** Quando um comentário de revisão implicar alterações de grande impacto (risco de regressão, mudanças estruturais, alterações em arquivos fora do escopo), o agente **não deve agir diretamente**. Em vez disso, deve **questionar o utilizador** sobre qual caminho seguir, apresentando as opções possíveis — uma das quais deve ser **responder ao comentador explicando o impacto que a alteração teria na atividade** (escopo, regressão, arquivos afetados), para que o revisor tenha visibilidade e possa reavaliar a sugestão.

4. **Commits**
   - Enviar **commits separados** por solicitação de revisão — não juntar tudo em um commit só, para o revisor localizar cada alteração com facilidade.

5. **Escopo**
   - Quando fizer sentido, mover alterações ou refatorações para o backlog e **avisar o revisor**.

6. **Justificativas**
   - Explicar escolhas: "Fiz desta forma por causa de X. Ficaria mais claro se eu renomear para Y?"

7. **Cortesia**
   - Agradecer as sugestões do revisor.

---

## Guia para o revisor do PR (avaliação)

Ao **avaliar** ou **revisar** um PR, seguir:

1. **Antes de olhar o diff**
   - Ler a **descrição do PR** e entender por que a mudança existe (bug, feature, refatoração).
   - Em caso de dúvida, **pedir esclarecimentos** antes de comentar no código.

2. **Papel**
   - Dar **feedback**, não ser porteiro. Objetivo é ajudar e garantir qualidade.

3. **Status**
   - Marcar o PR de forma clara: "esperando pelo autor", "rejeitado", "aprovado", etc.

4. **Perspectiva**
   - Tentar entender a perspectiva do autor antes de julgar código ou solução.

5. **Sugestões**
   - Sugerir alternativas assumindo que o autor pode já tê-las considerado. Usar tom de pergunta: "O que você acha de usar a biblioteca X neste caso?"

6. **Discussões longas**
   - Se a discussão ficar muito filosófica ou acadêmica, **o agente não deve acrescentar um comentário na PR** com essa sugestão. Em vez disso, **deve pedir ao utilizador** (a pessoa que solicitou a criação ou a revisão da PR no Claude Code) que seja ele a sugerir uma conversa (ex.: call no Teams) ao autor/revisores e, se fizer sentido, envolver outras pessoas do time. A ação fica a cargo do utilizador.

7. **Objetivo técnico**
   - Identificar maneiras de **simplificar** o código.

---

## Comportamento do agente em relação ao push

*   **Falha de validação do push — nunca usar `--no-verify`:**
    *   Se o push falhar por validação (hooks no cliente ou no servidor, políticas do remoto, etc.), o agente **nunca** deve usar `--no-verify` nem sugerir o seu uso. Bypassar a validação compromete a segurança e a integridade do repositório remoto.
    *   Nesses casos, o agente deve **informar que não é possível executar o push com segurança** e **comunicar ao utilizador o possível motivo do erro** (mensagem de saída do comando, hook que falhou, política rejeitada, etc.), para que o utilizador decida como proceder (corrigir a causa, ajustar commits ou branch, ou executar o push manualmente, assumindo a responsabilidade).
    *   Se a falha ocorrer no âmbito de um **plano de execução** em que existam **tarefas posteriores** dependentes do push (ex.: abrir PR, notificar equipe), o agente deve **solicitar explicitamente a ação do utilizador** e **aguardar a confirmação** antes de prosseguir com as próximas atividades. Não assumir que o push foi feito nem continuar o plano sem essa confirmação.

---

## Branch de destino da Pull Request

Ao **criar** ou **abrir** uma Pull Request, o agente deve seguir:

*   **Destino definido pela estratégia de branching:** A `BASE_BRANCH` é determinada pela estratégia do projeto (mesma heurística da skill /scrapforge:scrapforge-forge §4). Quando invocada pelo forge, a `BASE_BRANCH` já vem definida e deve ser respeitada.
*   **Padrão Git Flow/Trunk-based a partir da `main`:** O **padrão** passa a ser **`main`** (Trunk-based, com releases por tags / semantic-release). Abrir a PR da **branch local atual** para **`main`** quando a estratégia for Trunk-based.
*   **Legado Git Flow (`development`):** Quando o projeto for **legado em Git Flow** (heurística: existe `origin/development`, sem `.releaserc.json`/`tag_version.yml`), a `BASE_BRANCH` é **`development`** e a PR tem `development` como destino.
*   **Destino não resolvido:** Se a estratégia não puder ser determinada e não houver `BASE_BRANCH` definida pelo forge, o agente deve **questionar** o utilizador antes de abrir a PR. Não assumir `main`/`master` como destino sem confirmação da estratégia ou menção explícita.
*   **Pull Request em Draft:** As Pull Requests criadas pelo agente devem ser criadas **exclusivamente em modo Draft** (rascunho). Não abrir PRs já marcadas como prontas para revisão; o utilizador pode depois marcar a PR como pronta quando desejar.

---

## PRs de `development` para `main` (ou equivalente de release)

Quando a PR promove `development` (ou branch de integração) para `main`/`master`, o título e o corpo devem descrever **o que foi implementado**, não o processo de merge.

| Regra | Detalhe |
|-------|---------|
| **Título** | Descreve a funcionalidade entregue (ex.: `feat: Fluxo de Retorno Webhooks IORQ — US-01 + US-02`). Nunca usar "Merge de development para main" nem variações genéricas de merge. |
| **Corpo** | Descreve apenas o que é **novo** nesta release. Funcionalidades já revisadas e aprovadas em PRs anteriores (ex.: US-01 aprovada na PR #55) não devem ser re-descritas — apenas referenciadas numa nota curta com link para a PR original. |
| **Funcionalidades já revisadas** | Usar uma nota de contexto: _"Esta release inclui também o código da US-01, já revisada e aprovada na PR #55."_ Não repetir a descrição — o reviewer consulta a PR original se precisar de detalhe. |
| **Narrativa por funcionalidade nova** | Cada user story ou feature **nova** (não revista antes) deve ter a sua própria secção descrevendo o que faz, como e com que componentes. Não agrupar tudo num resumo genérico. |
| **Correções e melhorias avulsas** | Commits que não pertencem a nenhuma US (fixes de deps, CI, Docker, etc.) devem ter secção própria no corpo — não omitir. |
| **Referências** | Incluir links para as PRs de feature, épico/ClickUp e issues relacionadas. |
| **Linguagem proibida** | Não usar "merge de X para Y", "promoção de branch", "sync de branches" ou qualquer referência ao mecanismo de merge como descrição do conteúdo. |

**Porquê:** Um reviewer de `main` avalia o código pela primeira vez. Se o corpo diz apenas "merge de development", não há contexto para revisão. A descrição completa permite review autónomo sem depender de PRs anteriores.

---

## Checklist rápido para criação de PR

- [ ] Descrição explica **por que** a mudança existe (bug / feature / refatoração).
- [ ] Contexto e escopo estão claros.
- [ ] Commits organizados (um tema ou uma solicitação de revisão por commit, quando possível).
- [ ] Respostas e agradecimentos ao revisor preparados ou já feitos.

---

## Checklist rápido para revisão de PR

- [ ] Descrição do PR lida e entendida; dúvidas esclarecidas com o autor.
- [ ] Feedback em forma de perguntas/sugestões, não exigências.
- [ ] Sem sarcasmo, hipérboles ou linguagem que soe pessoal.
- [ ] PR marcado com status claro (esperando autor / aprovado / rejeitado).
- [ ] Sugestões de simplificação quando aplicável.

---

## Formato sugerido para comentários de revisão

Seguir o padrão OSNP da skill /scrapforge:cnv: **observação** (factual) + **necessidade** (opcional) + **pedido** (pergunta ou sugestão clara).

**Evitar (julgamento, exigência, linguagem alienante, selos de aprovação):**
- "Isso está errado."
- "Sempre fazemos assim."
- "Seu código não segue o padrão."
- "LGTM", "Looks good to me", "Approved", "Ship it" — selos de validação são proibidos; o agente não valida código.

**Preferir (observação + pedido):**
- "Não entendi o objetivo deste trecho; poderia esclarecer?"
- "O que você acha de renomear X para Y para ficar alinhado ao módulo Z?"
- "Que tal extrair isso para uma função `nomeClara`? Ajudaria na leitura."

Quando usar esta skill para **avaliar** um PR existente, aplicar os checklists e o código de conduta aos comentários e à descrição sugeridos. Quando usar para **criar** um PR, garantir que a descrição e o histórico de commits sigam o guia do autor.

### Severidade interna — não expor em comentários de PR

Classificações de severidade (`Blocker`, `Critical`, `Major`, `Minor`, `Nit`) são **dados internos** do processo de review (multi-spec-review, self-review, triagem). **Não devem aparecer** no texto de comentários inline publicados na PR.

O que comunicar ao autor:
- **Conventional Comments labels** (`suggestion`, `issue`, `praise`, `nitpick`, `thought`, `question`) — indicam a natureza do feedback
- **Decorators** (`blocking`, `non-blocking`) — indicam se bloqueia o merge ou não
- **Observação factual + sugestão** — o conteúdo do finding

| Formato interno (report/chat) | Formato na PR |
|-------------------------------|---------------|
| `suggestion (blocking): Título — [Major]` | `suggestion (blocking): Título` |
| `issue (blocking): Título — [Critical]` | `issue (blocking): Título` |
| `nitpick (non-blocking): Título — [Nit]` | `nitpick (non-blocking): Título` |

**Porquê:** Labels de severidade são úteis para triagem interna e decisão go/no-go, mas no contexto de uma PR geram atrito desnecessário — o autor lê "MAJOR" ou "CRITICAL" como julgamento de gravidade pessoal em vez de classificação técnica. Os labels CC + decorator já comunicam prioridade de forma construtiva (`blocking` = precisa resolver antes do merge; `non-blocking` = sugestão para considerar).

A severidade continua disponível para o utilizador no report interno (chat) e no mcp-saga. O review summary (corpo do review com matriz e decisão go/no-go) pode manter a matriz de severidade como contexto agregado — a restrição aplica-se apenas aos comentários inline dirigidos ao autor.

---

## Comentários na PR são registos — mesmo padrão para humanos e bots

Um comentário numa PR é um **registo público** do processo de revisão. Não existe diferença de tom, qualidade ou rigor entre responder a um revisor humano ou a um bot: ambos seguem a CNV (skill /scrapforge:cnv), os mesmos checklists de revisão e o mesmo código de conduta desta skill.

A **única diferença** ao interagir com bots de review é a **camada de integração**: comandos específicos que permitem ao bot reavaliar a resposta. O conteúdo da mensagem — observação factual, justificativa, pedido — é idêntico ao que se escreveria para um colega.

---

## Integração com Gemini Code Assist

O [Gemini Code Assist](https://github.com/marketplace/gemini-code-assist) é um GitHub App que actua como reviewer automático em PRs. Quando instalado, adiciona-se como reviewer e publica comentários inline com severidade (Critical, High, Medium, Low) e sugestões de código commit-ready.

### Comportamento automático

Ao abrir uma PR, o Gemini Code Assist:
- Adiciona `gemini-code-assist[bot]` como reviewer (≈ 5 min).
- Publica um **issue comment** com sumário e feedback geral.
- Adiciona **inline comments** nas linhas modificadas com sugestões de código que podem ser commitadas directamente pelo GitHub.

### Comandos disponíveis (issue comments)

Usar como **issue comment** na aba Conversation da PR — não funcionam em review comments inline.

| Comando | Descrição |
|---------|-----------|
| `/gemini review` | Solicita um novo code review no estado actual da PR. Útil após pushes adicionais. |
| `/gemini summary` | Gera um sumário das alterações da PR. |
| `/gemini help` | Lista os comandos disponíveis. |
| `/gemini <pergunta livre>` | Invoca o Gemini com uma pergunta no contexto da PR (ex.: `/gemini este endpoint precisa de rate limiting?`). |

### Interação em threads (issue comments e review comments)

| Método | Onde | Descrição |
|--------|------|-----------|
| `@gemini-code-assist <texto>` | Issue comment ou review comment | Mencionar o bot para fazer perguntas, pedir esclarecimentos ou contestar sugestões. O Gemini responde no mesmo fio. |
| Reply directo | Thread de um comentário do Gemini | Responder no fio de um inline comment do Gemini para discutir a sugestão — o bot detecta respostas de contributors e pode reagir. |

### Code suggestions commit-ready

O Gemini publica sugestões de código no formato de **GitHub suggested changes**. O autor pode:
- **Commit suggestion** — aceitar e commitar directamente pela interface do GitHub (botão "Commit suggestion").
- **Batch suggestions** — agrupar várias sugestões e commitar de uma vez.
- **Ignorar** — não commitar e responder no thread explicando por que a sugestão não se aplica.

### Memória persistente (aprendizagem automática)

Quando activada ([config](https://developers.google.com/gemini-code-assist/docs/customize-gemini-behavior-github)), o Gemini analisa threads de comentários ao merge da PR e extrai regras do feedback do time. Sugestões rejeitadas pelo autor geram regras que filtram comentários futuros — o bot aprende a não repetir feedback já recusado. Configurável via `memory_config.disabled` no `config.yaml`.

### Customização por repositório (`.gemini/`)

Dois ficheiros opcionais na raiz do repositório:

| Ficheiro | Propósito |
|----------|-----------|
| `.gemini/config.yaml` | Controla comportamento: severidade mínima (`comment_severity_threshold`), número máximo de comentários (`max_review_comments`), auto-review em PRs draft (`include_drafts`), ignore patterns, memória persistente. |
| `.gemini/styleguide.md` | Regras de estilo e convenções em linguagem natural que o Gemini segue durante o review (complementa a memória persistente). |

### Regras para o agente ao responder comentários (humanos e bots)

As regras abaixo aplicam-se a **qualquer comentário de revisão** — de revisores humanos ou do Gemini Code Assist. O conteúdo segue a CNV (skill /scrapforge:cnv). A camada de integração com o bot é indicada entre parênteses.

1. **Avaliar cada comentário** com o mesmo rigor — verificar se a sugestão é pertinente ao contexto, se não causa regressão e se não extrapola o escopo.
2. **Responder no fio do comentário** via MCP, explicando a decisão (aceitar, adaptar ou declinar com justificativa). _(Bot: incluir `@gemini-code-assist` na resposta para que o bot receba o contexto e possa reavaliar.)_
3. **Ao aceitar e implementar** — commitar a alteração e responder no thread confirmando o fix. _(Bot: se a sugestão veio como **suggested change**, usar o botão "Commit suggestion" do GitHub quando possível.)_
4. **Ao declinar** — responder no thread com justificativa factual (impacto, escopo, contexto que o revisor não tem). _(Bot: a memória persistente do Gemini aprende com estas interações e evita sugestões similares no futuro.)_
5. **Não aplicar sugestões cegamente** — nenhum revisor (humano ou bot) tem contexto completo do projecto. Avaliar sempre o impacto real antes de implementar.
6. **Pedir nova revisão após correcções** — _(Bot: usar `/gemini review` como issue comment para solicitar reavaliação após pushes com as correcções.)_
