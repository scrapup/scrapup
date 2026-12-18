---
name: regra-plantuml-diagrams
description: Usar notação PlantUML para diagramas em arquivos Markdown e quando o utilizador solicitar qualquer diagrama
user-invocable: false
paths:
  - "**/*.md"
  - "**/*.mdc"
metadata:
  obsidian_identifier: scrapforge:regra-plantuml-diagrams
---


# Diagramas em PlantUML

Ao criar ou editar arquivos `.md` ou `.mdc`, ou quando o utilizador solicitar qualquer tipo de diagrama (arquitetura, sequência, classe, componente, fluxo, C4, etc.), **sempre use a notação PlantUML**.

## Regras

1. **Notação obrigatória:** todo diagrama deve ser escrito em PlantUML (blocos ` ```plantuml ` com `@startuml`/`@enduml`).
2. **Skill obrigatória:** antes de gerar qualquer diagrama, leia e siga a skill /scrapforge:expert-plantuml.
3. **Nunca use Mermaid, ASCII art ou imagens externas** para representar diagramas. PlantUML é o padrão único.
4. **Código é fonte da verdade:** imagens PNG são derivadas do código `.puml`, nunca o contrário.
