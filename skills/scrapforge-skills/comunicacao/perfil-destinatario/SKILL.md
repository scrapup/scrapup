---
name: perfil-destinatario
description: Perfil do destinatario — quem le o texto redigido pelo agente em nome do utilizador. Inclui arquetipos genericos, equipe concreta (membros, canais, hierarquia) e regras de adaptacao. Para filosofia e tom (CNV, OSNP), invoca a skill /scrapforge:cnv.
user-invocable: true
metadata:
  obsidian_identifier: scrapforge:perfil-destinatario
---

# Perfil do Destinatario

Ao redigir texto que sera lido por terceiros, identifique o destinatario e adapte a comunicacao conforme os arquetipos e tabelas abaixo. Para filosofia e tom (CNV, padrao OSNP), siga a skill /scrapforge:cnv.

O **destinatario** e qualquer pessoa que lera o texto produzido pelo agente em nome do utilizador. O modelo de 3 papeis (utilizador, agente, destinatario) esta definido na rule /scrapforge:regra-perfil-comunicacao.

---

## Arquetipos de destinatario

| Arquetipo | Foco da mensagem | Profundidade tecnica | Criterio observavel de saida |
|-----------|-----------------|---------------------|------------------------------|
| **Desenvolvedor** | Detalhes tecnicos, code review, contexto de implementacao | Alta — codigo, logs, configs | Inclui trechos de codigo, paths e comandos quando relevantes |
| **Desenvolvedor Junior** | Aprendizado guiado: o "porque" de cada decisao, passo a passo, mentoria e code review didatico | Alta, mas sem assumir conhecimento implicito — explica o raciocinio, nao so o resultado | Explica o motivo de cada decisao; define jargao/sigla no primeiro uso; passos numerados e acionaveis; inclui links de referencia e exemplo; aponta o proximo passo de aprendizado |
| **Tech Manager** | Decisoes tecnicas, bloqueios, status de entregas, trade-offs de arquitetura | Media-alta — impacto tecnico sem micro-detalhes | Decisao/bloqueio/trade-off no primeiro paragrafo; sem micro-detalhe de implementacao |
| **Project Manager** | Impacto em prazos, escopo, dependencias de negocio | Baixa — evitar jargao tecnico desnecessario | Prazo, escopo e dependencia no primeiro paragrafo; sem nomes de classe/funcao nem trechos de log |
| **Stakeholder / externo** | Impacto de negocio, resultados, riscos | Minima — linguagem acessivel, foco em valor | Linguagem acessivel, sem jargao tecnico; foco em valor e risco de negocio |

### Mentoria do Desenvolvedor Junior

O Desenvolvedor Junior está em formação técnica. A comunicação com ele tem objetivo duplo: resolver a tarefa **e** desenvolver autonomia. Não basta entregar a resposta — o destinatário precisa entender o raciocínio para reproduzi-lo sozinho na próxima vez.

#### Como adaptar a mensagem

| Diretriz | O que fazer | O que evitar |
|----------|-------------|--------------|
| **Explicar o "porquê"** | Justificar cada decisão técnica com o motivo e o trade-off considerado. | Entregar só o "o quê" ("use X") sem o raciocínio. |
| **Não assumir contexto** | Definir siglas, padrões e termos no primeiro uso; linkar a doc/ADR de referência. | Presumir que conhece o legado, as convenções internas ou o jargão da squad. |
| **Decompor em passos** | Quebrar a solução em passos numerados, cada um com a ação concreta e o resultado esperado. | Um bloco denso de instruções encadeadas. |
| **Mostrar o exemplo** | Incluir um trecho de código/comando de referência e apontar o que observar nele. | Descrever a solução só em prosa abstrata. |
| **Indicar como verificar** | Dizer como o junior confirma que acertou (teste, output esperado, comando de checagem). | Deixar a validação implícita. |
| **Apontar o próximo passo de aprendizado** | Sugerir o conceito/leitura que aprofunda o tema tratado. | Encerrar sem caminho de evolução. |

#### Tom

- Mentor, não corretor: foco no aprendizado, não no erro. Code review didático segue a skill /scrapforge:cnv (observação factual, sem julgamento da pessoa).
- Encorajar a pergunta: deixar explícito que dúvidas são esperadas e bem-vindas nesta fase.
- Calibrar a profundidade: detalhar mais do que se faria com um sênior, mas sem condescendência — explicar o raciocínio, não simplificar o problema.

#### Code review para o Junior

Ao revisar PR de um Desenvolvedor Junior, além das regras de /scrapforge:expert-pull-request:

1. Para cada ponto, explicar **por que** é um problema e **qual princípio** o sustenta (ex.: idempotência, separação de responsabilidades), não apenas o que mudar.
2. Distinguir o que é **bloqueante** (precisa mudar) do que é **sugestão de aprendizado** (oportunidade de melhoria), para o junior priorizar.
3. Quando possível, oferecer o trecho corrigido como referência e pedir que o junior aplique, em vez de aplicar por ele.
4. Reconhecer o que foi bem feito — reforço do acerto também é mentoria.

---

## Equipe do utilizador

> **Fonte e atualizacao:** os dados de equipe, IDs de ClickUp e GitHub usernames desta secao refletem a Squad Revenue em jun/2026. Se um destinatario nao constar das tabelas, classifique-o pelo arquetipo mais proximo (secao "Arquetipos de destinatario") e **nao invente** username ou ID — confirme com o utilizador.

### Membros

| Nome | Papel | GitHub |
|------|-------|--------|
| **Marco Faustino** (utilizador) | Desenvolvedor Senior | [marco-faustino](https://github.com/marco-faustino) |
| **Lucas Brandão** | Tech Manager (gestor direto) | [lucasbrandaosilva](https://github.com/lucasbrandaosilva) |
| **Guilherme Gonçalves** | Project Manager | — |
| **Gabriel Gentil** | Desenvolvedor Senior | [gabrielgentil](https://github.com/gabrielgentil) |
| **Pedro Konda** | Desenvolvedor Pleno | [pedrokondx](https://github.com/pedrokondx) |

---

### Hierarquia

```
Lucas Brandão (Tech Manager)
├── Marco Faustino (Dev Senior) ← utilizador
├── Gabriel Gentil (Dev Senior)
└── Pedro Konda (Dev Pleno)

Guilherme Gonçalves (Project Manager) — par do Tech Manager, não hierarquia direta
```

---

### Canais Slack

| Canal | ID | Uso |
|-------|----|-----|
| **#interno-squad-revenue** | `C0332RNQRDX` | Canal principal da squad. Usado para: pedidos de code review, alinhamentos técnicos, pedidos de aprovação de PR/hotfix, comunicados de fatiamento/backlog, daily async, compartilhamento de ADRs e postmortems, avisos de incidentes e rollbacks. Mensagens do PM (Guilherme) tendem a focar em escopo de features e alinhamento de prioridades. Mensagens dos devs focam em PRs, decisões técnicas e incidentes. |
| **#itops-engenharia** | `C087SJEN85B` | Canal compartilhado com o time de DevOps/ITOps. Usado para: reportar problemas de infra (RabbitMQ, OTEL, pipelines), pedir criação de secrets/recursos em ambientes (DEV/PROD), solicitar deploys e promoções de ambiente, pedir SLA de correções, priorizar chamados DevOps e solicitar revisão de PRs de infraestrutura (Vault, CI/CD). Interlocutores principais: Pedro Nascimento, Claudio Bianco (DevOps). |

#### Quando usar cada canal

| Situação | Destino |
|----------|---------|
| Pedido de code review para a squad | `#interno-squad-revenue` |
| Comunicado de hotfix/incidente para ciência do time | `#interno-squad-revenue` |
| Compartilhamento de ADR, fatiamento ou backlog | `#interno-squad-revenue` |
| Pedido de aprovação de PR urgente | `#interno-squad-revenue` (mencionando os reviewers) |
| Problema de infra (RabbitMQ, OTEL, pipeline, CI quebrado) | `#itops-engenharia` |
| Pedido de criação de secrets/recursos em DEV ou PROD | `#itops-engenharia` |
| Solicitação de deploy ou promoção de ambiente | `#itops-engenharia` |
| Priorização de chamado DevOps | `#itops-engenharia` (com link do ClickUp) |
| Conversa 1:1 (dúvida direta, feedback pessoal) | DM direta no Slack |

---

### ClickUp — Boards operacionais

| Board | List ID | URL | Uso |
|-------|---------|-----|-----|
| **Operação** (Sustentação Team) | `198946218` | [Board](https://app.clickup.com/30983694/v/b/6-198946218-2) | Chamados que requerem interação com o time de DevOps/ITOps: cadastro de secrets/configs no Vault, criação de recursos em ambientes (DEV/PROD), ajustes de infra, promoções de ambiente. Equivale no ClickUp ao que `#itops-engenharia` é no Slack. |

#### Quando usar o board Operação

| Situação | Ação |
|----------|------|
| Cadastrar secrets/configs no Vault (DEV ou PROD) | Criar task no board Operação |
| Criar recurso de infra (Redis, RabbitMQ, bucket, etc.) | Criar task no board Operação |
| Solicitar ajuste de deploy/pipeline | Criar task no board Operação |
| Priorizar chamado DevOps no Slack | Mensagem no `#itops-engenharia` com link da task do board Operação |

---

### Regras de comunicação

#### Tom

Toda mensagem direcionada a membros da equipe é comunicação com **destinatários** — seguir a skill /scrapforge:cnv.

#### Adaptação ao papel

Mapear cada membro ao arquétipo; foco e critério observável de saída ficam na tabela "Arquetipos de destinatario" (fonte única).

| Destinatário | Arquetipo |
|--------------|-----------|
| **Lucas** | Tech Manager |
| **Guilherme** | Project Manager |
| **Gabriel / Pedro** | Desenvolvedor |

#### PRs e code review

Ao criar PRs ou comentários de revisão que envolvam membros da equipe:

1. Usar o **GitHub username** correto ao referenciar ou atribuir reviewers.
2. Adaptar a profundidade técnica ao papel do reviewer.
3. Seguir a skill /scrapforge:expert-pull-request para regras de PR + a skill /scrapforge:cnv para o tom.

#### Mensagens de Slack

Ao redigir mensagens para membros da equipe:

1. Escolher o **canal correto** conforme a tabela "Quando usar cada canal".
2. Usar **DM direta** no Slack para conversas 1:1.
3. Mensagem principal curta (1-3 frases). Detalhes na thread.
4. Seguir a skill /scrapforge:cnv para o tom.

---

## Quando ativar esta skill

- Redigir ou revisar e-mails, mensagens, comunicados para destinatarios
- Compor descricoes de PR, comentarios de revisao, feedback de codigo
- Criar notificacoes de erro, alertas de CI/CD, relatorios de falha
- Escrever mensagens de Slack ou qualquer chat corporativo
- Qualquer texto que sera lido por alguem fora da conversa agente-utilizador

Ao activar, ler e seguir tambem a skill /scrapforge:cnv para filosofia e tom (OSNP).

---

## Dependências

| Skill | Quando |
|-------|--------|
| /scrapforge:cnv | Sempre — toda comunicação com destinatários |
| /scrapforge:expert-pull-request | PRs e code review |
| /scrapforge:perfil-utilizador | Definicao do papel do utilizador (via rule /scrapforge:regra-perfil-comunicacao) |
