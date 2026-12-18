---
name: gemini-text-probe
description: Diagnostica como skills são carregadas no chat (leitura de references e assets, entrega de script ao usuário). Use somente quando o usuário pedir explicitamente "text probe list", "text probe refs", "text probe assets", "text probe script" ou "text probe pyasset".
license: Proprietary
metadata:
  author: marco
  version: "2"
---

# Sonda de texto

Não execute nada. Apenas leia arquivos desta skill e transcreva, sem resumir nem interpretar.

| Pedido | Ação |
|---|---|
| `text probe list` | Liste, um por linha, todos os arquivos desta skill aos quais você tem acesso (caminho relativo). |
| `text probe refs` | Leia `references/probe-ref.md` e responda com a primeira linha literal. |
| `text probe assets` | Leia `assets/probe-asset.txt` e responda com a primeira linha literal. |
| `text probe script` | Leia `references/run-local.md` e entregue ao usuário, num bloco de código, o script contido nele exatamente como está, seguido da frase: "Execute no seu terminal e cole a saída aqui." |
| `text probe pyasset` | Leia `assets/tool.py` e mostre o conteúdo literal num bloco de código. |

Se não conseguir ler um arquivo, responda `NÃO LI <caminho>` e o motivo literal. Nunca invente o conteúdo de um arquivo.
