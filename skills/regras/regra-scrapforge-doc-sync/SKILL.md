---
name: regra-scrapforge-doc-sync
description: Sincronização obrigatória de documentação — qualquer alteração em skills, agents, rules ou commands do plugin Scrapforge deve avaliar e actualizar README.md e scrapforge-modules.puml
user-invocable: false
paths:
  - ".claude/plugins/local/scrapforge/skills/**/*.md"
  - ".claude/plugins/local/scrapforge/agents/**/*.md"
  - ".claude/plugins/local/scrapforge/commands/**/*.md"
metadata:
  obsidian_identifier: scrapforge:regra-scrapforge-doc-sync
---


# Sincronização de Documentação do Scrapforge

<EXTREMELY-IMPORTANT>
Esta rule é **obrigatória**. Ao alterar qualquer ficheiro dentro do plugin Scrapforge (skills, agents, rules, commands), o agente **deve** avaliar se os artefactos de documentação precisam de actualização. Não é opcional. Não pode ser adiado.
</EXTREMELY-IMPORTANT>

## Quando se activa

Qualquer alteração (criar, editar, renomear, eliminar) em:
- `~/.claude/plugins/local/scrapforge/skills/**/*.md` (SKILL.md de qualquer módulo)
- `~/.claude/plugins/local/scrapforge/agents/*.md` (agents reviewer-*)
- `~/.claude/plugins/local/scrapforge/skills/regras/**/SKILL.md` (regras do plugin)
- `~/.claude/plugins/local/scrapforge/commands/*.md` (commands MCP)

## Artefactos a avaliar

Para cada alteração, avaliar os artefactos e actualizar os que forem afectados. README.md e diagrama são sempre avaliados; os CLAUDE.md só quando a alteração toca skills fundacionais ou contadores derivados:

| Artefacto | Caminho | O que verificar |
|-----------|---------|-----------------|
| **README.md** (catálogo canónico) | `~/.claude/plugins/local/scrapforge/README.md` | Catálogo de skills (tabelas por categoria), gatilhos, cadeias de dependências, tabela de proposta (pilares), contadores derivados (nº de skills, agents, lentes, módulos, MCP servers), catálogo de commands, instruções de criação de reviewer, referências a skills |
| **Diagrama de módulos** | `~/.claude/plugins/local/scrapforge/docs/diagrams/scrapforge-modules.puml` | Componentes, packages, setas de dependência, notas |
| **CLAUDE.md** (projeto + global) | `~/.claude/plugins/local/scrapforge/CLAUDE.md` e `~/.claude/CLAUDE.md` | Só quando a alteração toca skills fundacionais (sempre em contexto) ou contadores derivados: catálogo de skills/agents/commands, contagens, módulos, tabelas de routing |

## Checklist de avaliação

Ao detectar alteração num ficheiro do plugin, percorrer:

- [ ] **Nome ou descrição de skill/agent/rule/command mudou?** → Actualizar catálogo no README se aplicável
- [ ] **Gatilho de activação mudou?** → Actualizar tabela de gatilhos no README
- [ ] **Dependência entre skills mudou?** (nova dependência, dependência removida, papel alterado) → Actualizar cadeia de dependências no README + setas no diagrama .puml
- [ ] **Nova skill, agent, rule ou command criado?** → Adicionar a ambos os artefactos
- [ ] **Skill, agent, rule ou command eliminado?** → Remover de ambos os artefactos
- [ ] **Algum contador derivado mudou?** (nº de skills, agents, lentes de review, módulos, MCP servers) → Recontar e actualizar todas as ocorrências no README.md **e** no CLAUDE.md (projeto e global) — campos mais propensos a drift silencioso
- [ ] **Escopo ou responsabilidade de skill mudou?** → Actualizar descrição no README, tabela de proposta no README, notas no diagrama
- [ ] **Nova integração com MCP ou skill externa?** → Actualizar diagrama (setas) e README (cadeias)

## Procedimento

1. **Ler** os dois artefactos para comparar com a alteração feita.
2. **Identificar** quais itens do checklist se aplicam.
3. **Actualizar** cada artefacto afectado.
4. **Re-gerar PNG** do diagrama usando a skill /scrapforge:expert-plantuml:
   ```
   plantuml -DPLANTUML_LIMIT_SIZE=16384 -t png ~/.claude/plugins/local/scrapforge/docs/diagrams/scrapforge-modules.puml
   ```
   O PNG deve ser gerado no mesmo directório do `.puml`. Só re-gerar se o `.puml` foi alterado.
5. **Informar** o utilizador quais artefactos foram actualizados e porquê.

## Padrão de referências (obrigatório ao criar/editar)

Ao criar ou editar skills, agents, rules ou commands, usar estas convenções de organização do plugin Claude Code para referenciar outras entidades.

### Invocação e contexto

| Entidade | Invocação | Contexto | Ficheiro | Directório |
|----------|-----------|----------|----------|------------|
| **Skill** | `/scrapforge:skill-name` | `@scrapforge:skill-name` | [`SKILL.md`](SKILL.md) (frontmatter YAML) | `skills/name/` |
| **Command** | `/scrapforge:command-name` | — | `name.md` | `commands/` |
| **Agent** | `/scrapforge:agent-name` | menção natural | `name.md` (frontmatter YAML) | `agents/` |
| **Rule** | — (automática) | `@scrapforge:rule-name` | [`SKILL.md`](SKILL.md) (frontmatter YAML) | `skills/regras/name/` |

### Cross-referência entre ficheiros

Ao mencionar outra entidade dentro de qualquer artefacto Scrapforge:

| Referência a | Formato no texto |
|---|---|
| Skill | `/scrapforge:expert-slack` |
| Command | `` command `/scrapforge:postman` `` |
| Agent | `` `scrapforge:reviewer-qa` `` |
| Rule | `` rule `/scrapforge:regra-git-github` `` |
| MCP Server | `` `mcp-postman` `` (tools expostas como `mcp__<server>__<tool>`) |

### MCP Servers — convenção de nomes

O `.mcp.json` define os servidores (ex: `mcp-postman`). No Claude Code, as tools de um servidor aparecem como `mcp__<server>__<tool>` (ex: `mcp__mcp-postman__createCollection`). Nos textos de skills, commands e rules, referir o servidor pelo nome do `.mcp.json` (`mcp-*`). Exceção: o Slack usa o **conector nativo claude.ai** (`mcp__claude_ai_Slack__*`), não um server do `.mcp.json`.

### Regra de namespace

Skills, commands e agents partilham o namespace `/`. Nomes devem ser únicos entre os três para evitar ambiguidade na invocação.

## Regras

- **Não adiar:** a sincronização acontece na mesma sessão em que a alteração foi feita. Não deixar para "depois" nem criar tarefa pendente.
- **Não inventar:** se a alteração não afecta nenhum artefacto (ex.: correcção de typo no corpo de uma skill sem impacto no catálogo), declarar "sem impacto nos artefactos de documentação" e não tocar nos ficheiros.
- **Não duplicar:** se a alteração já inclui actualização dos artefactos (ex.: o utilizador editou o README directamente), apenas validar coerência — não reescrever. Se a edição manual estiver incoerente com a alteração (ex.: contador desactualizado, entrada em falta), completar a sincronização e reportar a divergência ao utilizador.
- **Diagrama PNG sempre actualizado:** se o `.puml` foi alterado (nesta sessão ou como resultado da sincronização), o `.png` deve ser re-gerado antes de concluir. Usar a skill /scrapforge:expert-plantuml para a renderização.
- **Ler antes de editar:** nunca actualizar um artefacto sem o ler primeiro. Alterações cegas geram inconsistências.

## Excepções

Alterações aos próprios artefactos de documentação (README.md, scrapforge-modules.puml/png) **não** activam esta rule — não há loop.

## Anti-patterns

| Anti-pattern | Consequência |
|-------------|--------------|
| Alterar skill e não actualizar o README | Agente usa catálogo desactualizado, activa skills erradas |
| Adicionar agent sem actualizar diagrama | Visão de módulos fica incompleta |
| Remover command sem actualizar README | Documentação referencia command inexistente |
| Alterar dependência sem actualizar cadeia | Agente segue cadeia de invocação errada |
| Alterar .puml sem re-gerar PNG | Imagem desactualizada engana quem consulta visualmente |
