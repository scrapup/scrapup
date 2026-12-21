# Fixtures de teste — multi-spec-review

Fixtures consumidos pela suite de testes dos scripts `msr-*.sh` (review pack). Sem node_modules nem .git — os testes fazem `git init` em copia temporaria.

| Cenario | Fixture |
| --- | --- |
| Repo NestJS simulado: aliases (`@cache/*`, `@shared/*`), DI (`@Inject` token importado, string literal sem provider, `@InjectRepository`, token dinamico, classe implicita), imports relativo/alias/externo/dinamico | `nestjs-mini/` |
| Exclusao de arquivo sensivel | `nestjs-mini/.env` |
| Arquivo grande (>150 linhas) para diff-first | `nestjs-mini/src/payment/big-file.service.ts` |
| Testes associados ao service | `nestjs-mini/src/payment/payment.service.spec.ts` |
| Retorno canonico completo (metrics com turns/exceptional_reads/limitations_noted como objeto) | `returns/retorno-valido.json` |
| Dedup cross-spec (mesmo file:line do f001 do retorno-valido) | `returns/retorno-valido-2.json` |
| Formato antigo aceito (`limitations_noted` como string) | `returns/retorno-formato-antigo.json` |
| Rejeicao: sem bloco `metrics` | `returns/retorno-invalido-sem-metrics.json` |
| Rejeicao: `severity` fora do enum | `returns/retorno-invalido-severidade.json` |
| Rejeicao: JSON malformado | `returns/retorno-invalido-malformado.json` |
