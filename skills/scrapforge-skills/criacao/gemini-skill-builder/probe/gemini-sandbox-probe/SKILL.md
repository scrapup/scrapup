---
name: gemini-sandbox-probe
description: Diagnostica o ambiente de execução de scripts de skills (Python, Bash, rede, arquivos, timeout). Use somente quando o utilizador pedir explicitamente "probe env", "probe network", "probe files" ou "probe sleep".
license: Proprietary
metadata:
  author: marco
  version: "1"
---

# Sonda de ambiente

Execute exatamente o comando correspondente ao pedido e devolva a saída **completa e literal**, num bloco de código, sem resumir nem interpretar.

| Pedido | Comando |
|---|---|
| `probe env` | `python3 scripts/probe.py env` e depois `bash scripts/probe.sh` |
| `probe network` | `python3 scripts/probe.py network` |
| `probe files` | `python3 scripts/probe.py files` |
| `probe sleep N` | `python3 scripts/probe.py sleep N` |

Regras:

- Se não conseguir executar um script, responda `NÃO EXECUTEI`, o comando tentado e o motivo literal.
- Se o script falhar, devolva o erro literal (stderr/traceback).
- Ao final de `probe files`, leia você mesmo `references/probe-ref.md` e informe a primeira linha encontrada (ou `NÃO LI` e o motivo).
