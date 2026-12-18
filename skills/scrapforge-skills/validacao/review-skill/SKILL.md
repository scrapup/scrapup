---
name: review-skill
description: Valida skills, agents, rules, commands e outros artefatos de instrução despachando o agent reviewer-prompt-engineering (12 dimensões) e consolidando o veredito go/no-go. Use ao revisar skill nova ou alterada, validar qualidade de prompt engineering de um artefato, ou quando o utilizador pedir "revisar skill", "validar skill", "review de prompt", "analisar instruções".
metadata:
  obsidian_identifier: scrapforge:review-skill
---

# Review de Skill — Prompt Engineering

Despache o agent `scrapforge:reviewer-prompt-engineering` contra os artefatos de instrução indicados e consolide o veredito. Esta skill orquestra o review; quem avalia é o agent.

## Quando usar / não usar

**Usar** ao validar a qualidade de instrução de um ou mais artefatos: skill (`SKILL.md`), agent, rule, command, prompt de sistema, playbook ou template.

**Não usar** (delegar):
| Necessidade | Destino |
|---|---|
| Integração Claude Code (frontmatter, precedência, MCP, hooks) | agent `scrapforge:reviewer-claude` |
| Review multi-lente completo (9 reviewers em paralelo) | `/scrapforge:multi-spec-review` |
| Revisão de código executável (não de instrução) | `reviewer-clean-code`, `reviewer-qa` |

## 1. Resolver os alvos

Identifique os artefatos a revisar no pedido — paths de `SKILL.md`, agents, rules ou commands. Aceite múltiplos.

- Se nenhum alvo foi indicado, pergunte quais antes de prosseguir. Não assuma o último arquivo editado.
- Confirme que cada path existe (Glob/Read) antes de despachar. Path inexistente: reporte e não despache.

## 2. Despachar o reviewer

Para cada alvo, invoque o agent `scrapforge:reviewer-prompt-engineering` em Modo Validação. Múltiplos alvos: despache em paralelo — uma chamada do Agent por alvo, todas na mesma mensagem (ver `/scrapforge:dispatching-parallel-agents`).

Forneça ao agent o que ele não infere sozinho lendo o arquivo:
- path do artefato;
- o que o artefato faz e suas fronteiras (o que delega a outras skills/agents/commands);
- artefatos irmãos relevantes e tools MCP que ele usa;
- a spec/task ou intenção, se houver.

Prompt a passar ao agent:
```
Revise o artefato <path> sob as 12 dimensões de prompt engineering, em Modo Validação.
Contexto: <o que faz, fronteiras, irmãos, tools MCP, intenção>.
Retorne findings com severidade, referência (file:linha), impacto e correção concreta,
mais a decisão go/no-go e o sumário por dimensão.
```

O agent apenas lê e avalia (Read/Grep/Glob). Não peça a ele que edite arquivos nem execute correções.

## 3. Consolidar o resultado

Reúna os retornos e apresente:

1. **Tabela agregada** — uma linha por alvo:

| Artefato | Decisão | Blocker | Critical | Major | Minor/Nit | praise |
|---|---|---|---|---|---|---|

2. **Findings por artefato** — reproduza os findings do agent na íntegra para Blocker/Critical/Major (não resuma bloqueadores); Minor/Nit podem ir condensados.
3. **Decisão agregada**: NO-GO se qualquer alvo tem Blocker ou Critical; GO condicional se o pior é Major; GO se só Minor/Nit.

## 4. Após o veredito

Não corrija automaticamente. Apresente o veredito e aguarde a decisão do utilizador sobre aplicar correções.

Quando o utilizador aprovar correções:
- aplique cirurgicamente, no escopo do alvo (Legacy Consistency, D11);
- re-despache o reviewer no alvo corrigido para confirmar que os bloqueadores caíram.

## Contrato de saída

- **Alvos**: paths revisados.
- **Tabela agregada**: decisão + contagem de severidades + praise por alvo.
- **Findings**: por alvo, com referência `file:linha`, impacto e correção.
- **Decisão agregada**: GO | GO condicional | NO-GO, com as condições (Major+) listadas.
- **Lacunas**: alvo não encontrado, agent sem retorno, dimensão não avaliável — declare explicitamente.

## Integração

- **Motor**: agent `scrapforge:reviewer-prompt-engineering` (12 dimensões; Modo Validação).
- **Lente complementar**: agent `scrapforge:reviewer-claude` (integração Claude Code).
- **Paralelismo**: `/scrapforge:dispatching-parallel-agents`.
- **Tom dos comentários**: `/scrapforge:cnv`.
- **Self-review antes de commit/PR**: `/scrapforge:verification-before-completion`.
