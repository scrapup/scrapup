# Gemini Enterprise — especificação de skills

Fontes:
- Doc oficial: https://docs.cloud.google.com/gemini/enterprise/docs/skills — lida em 2026-11-16.
- Observação empírica no Gemini Chat: `references/script-policy.md` (sondas de 2026-11-16).

Em conflito, **a observação prevalece** sobre a doc. Se detectar divergência nova (ex.: mensagem de erro do Gemini que estas regras não explicam), **não altere** este arquivo nem `scripts/validate.py`: descreva a divergência ao utilizador (mensagem literal + regra afetada) e siga a regra atual.

## Estrutura

```
my-skill/
├── SKILL.md       # obrigatório
├── references/    # opcional — carregado sob demanda; scripts para o utilizador do chat ficam aqui, em .md
└── assets/        # opcional — templates, imagens, dados (sem arquivo de código)
```

A doc oficial prevê `scripts/` (Python/Bash). **Não use:** o Gemini Chat recusa carregar skills com arquivo de código (ver `script-policy.md`).

## Frontmatter

| Campo | Obrigatório | Regra | Regra do validador |
|---|---|---|---|
| `name` | sim | 1-64 chars; `a-z`, `0-9`, `-`; sem `-` nas pontas; sem `--`; igual à pasta pai | E-NAME-* |
| `description` | sim | 1-1024 chars (limite rígido; acima disso o upload falha) | E-DESCRIPTION-* |
| `license` | não | ≤ 1024 chars; não vazio se presente (SPDX ou `Proprietary`) | E-LICENSE-* |
| `metadata` | não | mapa; chaves string; valores string ou lista de strings | E-METADATA-* |

- O bloco começa na primeira linha do arquivo, entre `---`.
- Corpo Markdown: ≤ 500.000 chars (E-BODY-LENGTH).
- Outras chaves não são documentadas; o upload as aceita (observado), mas não têm efeito (W-UNKNOWN-KEY / W-CLAUDE-KEY).

## Upload e ZIP

| Regra | Valor | Regra do validador |
|---|---|---|
| Formato | `SKILL.md` avulso ou ZIP | — |
| `SKILL.md` | exatamente um, na raiz ou numa única pasta de topo | E-SKILLMD-* |
| Tamanho | ≤ 100 MB compactado e descompactado | E-ZIP-SIZE, E-TOTAL-SIZE |
| Arquivos | ≤ 100 | E-FILE-COUNT |
| Profundidade | ≤ 10 níveis a partir da raiz da skill | E-DEPTH |
| Caminhos | sem `..`, sem duplicados | E-PATH, E-DUPLICATE |
| Código | Doc oficial: Python e Bash. **Observado no Gemini Chat: qualquer arquivo de código impede o carregamento** | E-CODE-FILE |

Regras adicionais do validador (conservadoras, não documentadas): symlinks rejeitados (E-SYMLINK); arquivo de texto iniciado por shebang gera aviso (W-SHEBANG).

## Ativação

- Automática pela `description` (gatilho principal), por menção `@`/`/` ou pedido explícito no prompt.
- Não é possível invocar agente e skill no mesmo prompt; skills não ficam disponíveis para agentes.
- O modelo lista os arquivos da skill e lê `references/` sob demanda (observado).

## Edições e administração

- Criar/subir: Standard, Plus, Pay-as-you-go. Frontline: só usa skills Google-managed e compartilhadas.
- O admin precisa ativar o recurso de skills (e o compartilhamento, que pode exigir aprovação).

## Erro de upload "Request contains an invalid argument"

Verificar, nesta ordem: frontmatter entre `---` na primeira linha; `name`/`description` dentro dos limites; caracteres do `name` e igualdade com a pasta pai; regras do ZIP.

## Checklist manual (sem Python)

- [ ] Um único `SKILL.md`, na raiz da skill, frontmatter na linha 1
- [ ] `name` válido e igual à pasta
- [ ] `description` entre 1 e 1024 chars
- [ ] `license` não vazio, se presente; `metadata` só strings/listas de strings
- [ ] Corpo ≤ 500.000 chars
- [ ] ≤ 100 arquivos, profundidade ≤ 10, sem `..`, sem symlinks
- [ ] Nenhum arquivo de código em qualquer pasta; scripts só como bloco de código em `references/*.md`
