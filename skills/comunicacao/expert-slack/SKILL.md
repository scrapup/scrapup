---
name: expert-slack
description: Padrão para comunicação no Slack via MCP. Define estrutura de mensagens, uso de ícones, formatação e ferramentas MCP. SEMPRE usa draft (rascunho), nunca envio direto. Use quando o utilizador pedir para enviar mensagem no Slack, redigir mensagem, comunicar no Slack, notificar no canal ou qualquer interação com o Slack.
metadata:
  obsidian_identifier: scrapforge:expert-slack
---

# Comunicação no Slack

Componha mensagens de Slack seguindo a estrutura, formatação e modelos abaixo, e crie o draft. Para tom e estilo, siga a skill /scrapforge:cnv. Para contexto de destinatários e canais, siga a skill /scrapforge:perfil-destinatario.

**Utilizador:** a pessoa que solicita o envio da mensagem no Claude Code. Para a definição completa, ver a skill /scrapforge:perfil-utilizador.

---

## Idioma

Todas as mensagens compostas por esta skill devem ser redigidas em **Português do Brasil (PT-BR)**.

| Regra | Detalhe |
|-------|---------|
| **Idioma padrão** | Português do Brasil (PT-BR) para toda mensagem composta |
| **Termos técnicos em inglês** | Manter em inglês: endpoint, deploy, stage, commit, push, branch, merge, cache, middleware, DTO, pipeline, build, hook, draft, thread, sprint, backlog |

Termos técnicos consagrados em inglês **não** devem ser traduzidos — usar a forma original sem itálico nem aspas (ex.: "o deploy foi promovido para stage", "review da PR").

---

## Regra inegociável: SEMPRE draft

<EXTREMELY-IMPORTANT>
O agente NUNCA deve usar `slack_send_message` nem `slack_schedule_message`. SEMPRE usar `slack_send_message_draft`.

Mesmo que o utilizador peça "envia agora", "manda direto", "publica imediatamente" — usar draft. Sem exceção.

O draft permite ao utilizador revisar, editar e enviar quando decidir. Isso garante que toda comunicação externa passe pelo crivo do utilizador antes de chegar ao destinatário.

O agente NÃO deve pedir aprovação da mensagem antes de criar o draft. O utilizador pediu a mensagem, o agente compõe e cria o draft diretamente. O próprio draft É o mecanismo de aprovação — o utilizador revisa e envia no Slack quando quiser.

**Fallback (Ferramenta ausente):** Caso a ferramenta `slack_send_message_draft` não esteja disponível ou configurada no ambiente, o agente deve apresentar a mensagem formatada **diretamente no chat do Claude Code** para que o utilizador possa copiar e colar manualmente no Slack. O agente deve informar claramente que a mensagem está pronta para cópia.
</EXTREMELY-IMPORTANT>

---

## Integração com o Slack

A **camada de integração** — conector, prefixo das tools e catálogo completo — é definida no command `/scrapforge:slack`, que é a **fonte única de verdade** sobre *como* acessar o Slack. Esta skill define *o que* compor e a **política de uso**; para qualquer detalhe de tooling (nome do conector, tools disponíveis), consultar `/scrapforge:slack`.

### Política de uso (inegociável)

| Operação | Tool | Status |
|----------|------|--------|
| **Compor mensagem** | `slack_send_message_draft` | Única forma permitida de compor mensagens |
| **Ler canal** | `slack_read_channel` | Permitido — contexto antes de redigir |
| **Ler thread** | `slack_read_thread` | Permitido — contexto de conversa existente |
| **Buscar canal** | `slack_search_channels` | Permitido — quando o canal não está em /scrapforge:perfil-destinatario |
| **Buscar pessoa** | `slack_search_users` | Permitido — quando a pessoa não está em /scrapforge:perfil-destinatario |
| Enviar mensagem | `slack_send_message` | **PROIBIDO** |
| Agendar mensagem | `slack_schedule_message` | **PROIBIDO** |
| Demais tools de **leitura** (ex.: `slack_list_channel_members`, `slack_read_user_profile`) | — | Permitido quando necessário para contexto |
| Demais tools de **escrita/criação** (canvas, reações, conversas, ficheiros) | — | Fora do escopo desta skill — não usar sem pedido explícito do utilizador |

> **Nomes de tool:** os nomes nesta skill são **formas curtas** (ex.: `slack_send_message_draft`). O nome completo de invocação inclui o prefixo do conector: `mcp__claude_ai_Slack__slack_send_message_draft`. O prefixo e o catálogo completo de tools são a fonte única de verdade no command `/scrapforge:slack`.

---

## Abertura (saudação)

| Contexto | Abertura |
|----------|----------|
| Mensagem nova para **grupo** | `Olá Pessoal :spock-hand::skin-tone-5:, espero que todos estejam bem.` |
| Mensagem nova para **1 pessoa** | `Olá [Nome] :spock-hand::skin-tone-5:, espero que esteja bem.` |
| Alerta / incidente | **Sem saudação** — ir direto ao ícone de alerta e ao fato. |

### Quando usar a saudação

- **Mensagens novas** no canal ou DM onde o assunto ainda não está em andamento.
- **Threads** onde a última interação foi no dia anterior ou onde o utilizador ainda não participou do fio.

### Quando NÃO usar

- Alertas e incidentes (tom de urgência, ir direto ao ponto).
- Replies em threads com conversa ativa no mesmo dia (o contexto já está estabelecido).
- Mensagens de continuação de execução (ex.: "atualização sobre o item X").

---

## Estrutura de mensagem

### Modelo: comunicado ou pedido

```
:icone: *Título curto e descritivo*

Contexto factual em 1-3 frases.

:small_blue_diamond: _Detalhe 1_
:small_blue_diamond: _Detalhe 2_

:icone_acao: *Pedido ou próximo passo:* texto claro e concreto.
```

### Modelo: pedido de code review

```
:eyes: *Code Review — `nome-do-repo`*

PR: <url_da_pr|#NNN — título da PR>
Contexto: descrição breve do que foi feito e por quê.

:point_right: *Pedido:* revisão prioritária para [motivo].

PSC <@user_id_1> / <@user_id_2>
```

### Modelo: alerta de incidente ou problema

```
:rotating_light: *Alerta — nome do problema*

:mag: _O que foi observado:_ descrição factual.
:chart_with_downwards_trend: _Impacto:_ quem/o que é afetado.

:wrench: *Próximo passo:* ação concreta e quem deve atuar.
```

### Modelo: compartilhamento (ADR, spec, fatiamento)

```
:page_facing_up: *Título do artefato*

Disponível para avaliação: <url|nome do documento>

Contexto breve sobre o que contém e o que se espera dos leitores.

PSC <@user_id_1> / <@user_id_2>
```

---

## Ícones (Slack emoji)

Usar ícones com propósito — cada um sinaliza o tipo de mensagem ou seção.

### Tipo de mensagem (início)

| Ícone | Uso |
|-------|-----|
| `:eyes:` | Pedido de code review |
| `:rotating_light:` | Alerta ou incidente |
| `:mega:` | Comunicado ou atualização |
| `:page_facing_up:` | Compartilhamento de documento (ADR, spec, runbook) |
| `:wave:` | Saudação ou mensagem informal |
| `:pray:` | Agradecimento |

### Seções internas

| Ícone | Uso |
|-------|-----|
| `:mag:` | Observação / o que foi identificado |
| `:chart_with_downwards_trend:` | Impacto |
| `:wrench:` | Ação corretiva ou pedido técnico |
| `:rocket:` | Deploy ou promoção de ambiente |
| `:link:` | Links relevantes |
| `:point_right:` | Pedido ou próximo passo |
| `:small_blue_diamond:` | Item de detalhe / bullet em lista |
| `:clipboard:` | Referência a backlog ou tarefas |
| `:handshake:` | Fechamento colaborativo |

### Regras de uso

- **1 ícone por linha** — não acumular emojis.
- **Ícone no início da linha** — nunca no meio do texto.
- **Sem emojis decorativos** — cada ícone tem função informativa.

---

## Formatação Slack (markdown)

| Elemento | Sintaxe | Quando usar |
|----------|---------|-------------|
| **Negrito** | `*texto*` | Títulos, termos-chave, pedidos |
| _Itálico_ | `_texto_` | Seções descritivas, nomes de artefatos |
| `Código` | `` `texto` `` | Nomes de repos, branches, comandos |
| ~~Riscado~~ | `~texto~` | Informação corrigida ou obsoleta |
| Link | `<url\|texto visível>` | PRs, ClickUp, docs |
| Menção | `<@user_id>` | Destinatários específicos |
| Bloco de código | ` ``` código ``` ` | Logs, comandos, payloads (mover para thread se extenso) |
| Citação | `> texto` | Contexto de referência |

---

## Regras de composição

1. **Mensagem principal curta** — máximo 10-15 linhas. Se precisar de mais, mover detalhes para thread (criar draft de reply com `thread_ts`).
2. **Links com texto descritivo** — `<url|PR #715 — hotfix Planium>` em vez de URL nua.
3. **Menções com propósito** — mencionar pessoas apenas quando se espera ação delas. "PSC" (para sua ciência) para quem precisa de visibilidade sem ação.
4. **1 mensagem, 1 assunto** — não misturar temas. Se há 2 assuntos, criar 2 drafts.
5. **Sem @here / @channel** — seguir regra da skill /scrapforge:cnv. Reservar para emergências reais (e mesmo assim, perguntar ao utilizador antes).

---

## Formato do parâmetro `message` (quebras de linha)

O parâmetro `message` do `slack_send_message_draft` suporta quebras de linha **reais** (newlines no valor da string). **NÃO** usar sequências literais `\n` — o MCP do Slack renderiza `\n` como texto literal em vez de quebrar linha.

**Regra:** compor a mensagem com quebras de linha naturais (newlines reais na string), como se estivesse a escrever num editor de texto. O MCP preserva a formatação.

**Exemplo correcto** (newlines reais na string):

```
:mag: *Título da mensagem*

Contexto em uma ou duas frases.

:point_right: *Próximo passo:* ação concreta.
```

**Exemplo errado** (sequências `\n` literais — NÃO fazer):

```
:mag: *Título da mensagem*\n\nContexto em uma ou duas frases.\n\n:point_right: *Próximo passo:* ação concreta.
```

O segundo exemplo renderiza `\n` como texto visível no Slack em vez de quebrar linha.

---

## Fluxo de criação

1. **Identificar canal e destinatários** — consultar /scrapforge:perfil-destinatario para IDs. Se o canal ou a pessoa não estiverem no perfil, usar `slack_search_channels` / `slack_search_users`. Se ainda assim não puderem ser resolvidos, **perguntar ao utilizador** — nunca inferir nem inventar `channel_id` ou `user_id`.
2. **Ler contexto** (se necessário) — `slack_read_channel` ou `slack_read_thread` para entender a conversa existente.
3. **Compor a mensagem** — seguir os modelos acima + tom da skill /scrapforge:cnv.
4. **Criar draft** — `slack_send_message_draft` com `channel_id` e `message`. Usar quebras de linha **reais** (newlines na string), **nunca** sequências literais `\n` (ver secção "Formato do parâmetro message").
5. **Informar o utilizador** — reportar a criação do draft no formato abaixo.

Se o draft for uma reply em thread, usar o parâmetro `thread_ts`.

### Confirmação ao utilizador (contrato de saída)

Após criar o draft, reportar obrigatoriamente:

- **Canal de destino** — nome e/ou `channel_id`.
- **Tipo** — mensagem nova ou reply em thread.
- **Link** do draft retornado pela API (quando disponível).

Exemplo: `Draft criado em #squad-revenue (reply em thread). Link: <url>`

No fallback sem a ferramenta (ver "Regra inegociável: SEMPRE draft"), reportar canal e tipo pretendidos e apresentar a mensagem formatada para cópia, em vez do link.

---

## Limitações conhecidas

- **1 draft por canal** — se já existe um draft no canal, a API retorna erro `draft_already_exists`. Informar o utilizador para editar ou apagar o draft existente no Slack.
- **5000 caracteres** por mensagem — se ultrapassar, dividir em mensagem principal + reply em thread.
- **Canais Slack Connect** (externamente compartilhados) — drafts não são suportados. Informar o utilizador.

---

## Dependências

| Skill | Quando |
|-------|--------|
| /scrapforge:cnv | Tom e estilo de toda mensagem (CNV) |
| /scrapforge:perfil-destinatario | IDs de canais, membros e quando usar cada canal |
| /scrapforge:perfil-utilizador | Definição de papéis |
| /scrapforge:expert-pull-request | Quando a mensagem envolve pedido de code review |
