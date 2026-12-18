# Política de scripts — Gemini Enterprise (Gemini Chat)

Evidência: sondas `probe/gemini-sandbox-probe` (v1, com scripts) e `probe/gemini-text-probe` (v2, só texto), executadas pelo utilizador em 2026-11-16 no Gemini Chat.

## Regra

O Gemini Chat **não executa** scripts e **recusa carregar** qualquer skill que contenha arquivo de código, em qualquer pasta. Quando uma skill precisa de uma operação determinística (cálculo, contagem, parsing ou transformação cujo resultado precisa ser exato), o script é **entregue ao utilizador do chat**, que o executa no próprio terminal e cola a saída de volta.

| Proibido | Permitido |
|---|---|
| Qualquer arquivo de código (`.py`, `.sh`, `.js`, `.ps1`, binários...), em `scripts/`, `assets/` ou qualquer pasta | Script como bloco de código dentro de um `.md` em `references/` |
| Instrução para o Gemini "executar" um script | Instrução para o Gemini **mostrar** o script e pedir ao utilizador do chat que execute e cole a saída |
| Arquivo de texto iniciado por shebang (`#!`) — aviso W-SHEBANG | Arquivos de dados: `.md`, `.txt`, `.json`, `.csv`, `.yaml` |

## Evidência

| Capacidade | Resultado observado | Regra do validador |
|---|---|---|
| Upload de ZIP com `scripts/*.py` e `scripts/*.sh` | Aceito pela tela de upload | — |
| Acionar skill com `scripts/` | Recusada pelo modelo: "contém código executável ou scripts, o que não é suportado no ambiente do Gemini Chat" | E-CODE-FILE |
| Acionar skill com `.py` fora de `scripts/` (`assets/tool.py`) | Recusada: "contém código executável ou scripts (como arquivos .py)" | E-CODE-FILE |
| Acionar skill só com Markdown/texto | Carregada | — |
| Bloco de código bash dentro de `references/*.md` | Não impede o carregamento | — |
| Modelo lista os arquivos da skill | Sim — listagem igual ao conteúdo do ZIP | — |
| Modelo lê `references/` | Sim — `PROBE-REF-OK` literal | — |
| Modelo entrega script de `references/*.md` ao utilizador do chat | Sim — script literal + "Execute no seu terminal e cole a saída aqui." | — |
| Chave não documentada no frontmatter (`user-invocable`) | Upload aceito | W-CLAUDE-KEY / W-UNKNOWN-KEY (aviso) |
| Execução de Python/Bash, rede, pip, disco, timeout | Não aplicável — nenhum script é executado | — |

## Não verificado

| Item | Situação |
|---|---|
| Leitura de `assets/` pelo modelo | Arquivo aparece na listagem; leitura não confirmada |
| Invenção de conteúdo para arquivo inexistente | Não testado |
| Acionamento indevido (prompt sem relação com a skill) | Não testado |
| Extensões de código além de `.py` | Bloqueadas por precaução (lista `CODE_EXTS` em `scripts/validate.py`); só `.py` foi observado |
| Outras superfícies do Gemini Enterprise além do Gemini Chat | Fora do escopo da sonda |

## Padrão para skills geradas

Coloque o script em `references/<nome>.md`. A fence usa a linguagem real do script, e a seção "Como executar" diz exatamente o comando que o utilizador do chat digita.

Bash:

````markdown
# <Nome da operação>

Script para o utilizador do chat executar no próprio terminal. Requisitos: <ex.: bash, jq>.

```bash
<script>
```

Como executar: copie o bloco inteiro, cole no terminal e pressione Enter.

Saída esperada: <formato>.
````

Python:

````markdown
# <Nome da operação>

Script para o utilizador do chat executar no próprio terminal. Requisitos: Python 3.10+, sem dependências externas.

```python
<script>
```

Como executar: salve o bloco como `<nome>.py` e rode `python3 <nome>.py <argumentos>`.

Saída esperada: <formato>.
````

No `SKILL.md`, instrua o Gemini a: (1) mostrar o script de `references/<nome>.md` sem alterá-lo, junto com o "Como executar"; (2) pedir ao utilizador do chat que execute e cole a saída; (3) interpretar a saída colada. Nunca peça ao Gemini para executar o script.
