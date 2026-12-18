---
name: expert-postman
description: "Cria, atualiza e sincroniza collections de testes de API no Postman via tools do MCP server mcp-postman (command /scrapforge:postman). Use quando o utilizador pedir para criar, atualizar, organizar ou sincronizar testes de endpoints do repositorio atual com pastas, requests, scripts e environments."
metadata:
  obsidian_identifier: scrapforge:expert-postman
---

# Expert Postman — Collection Sync via MCP

## Objetivo

Criar e manter testes de endpoints no Postman para o repositorio atual com sincronizacao agil e deterministica, usando as tools do MCP server `mcp-postman`.

## Estrategia padrao (obrigatoria)

1. Operar via tools do MCP server `mcp-postman` (command `/scrapforge:postman`). Esta e a estrategia padrao para toda criacao, atualizacao e sincronizacao.
2. Usar a API HTTP oficial do Postman (`https://api.getpostman.com` com `Authorization: Bearer ${POSTMAN_API_KEY}`) **apenas como fallback documentado**: quando o MCP server estiver indisponivel ou uma operacao necessaria nao tiver tool MCP correspondente. Registrar no resumo qual via foi usada e por que.
3. Sempre finalizar com sincronizacao da collection e do environment quando houver criacao/atualizacao.

### Mapeamento passo → tool MCP

| Passo | Tool MCP (`mcp__mcp-postman__*`) |
|-------|----------------------------------|
| Resolver workspace informado pelo utilizador | `getWorkspaces` (filtrar por nome/ID) → `getWorkspace` |
| Verificar collection/environment existentes | `getCollections` / `getEnvironments` |
| Criar collection | `createCollection` |
| Sincronizar collection por UID (substituicao completa) | `getCollection` (preservar metadados) → `putCollection` |
| Adicionar request | `createCollectionRequest` |
| Atualizar request | `updateCollectionRequest` |
| Criar/atualizar pasta | `createCollectionFolder` / `updateCollectionFolder` |
| Criar environment | `createEnvironment` |
| Sincronizar environment por UID | `putEnvironment` |
| Executar collection (validacao) | `runCollection` |

### Error mapping e limite de repair loop

- **401 (auth)**: a key e invalida ou expirou. Revalidar `POSTMAN_API_KEY`, abortar a operacao e reportar; nao reexecutar com a mesma credencial.
- **404 em PUT por UID**: o UID nao existe mais. Recriar o recurso (`createCollection` / `createEnvironment`) e guardar o novo UID.
- **429 (rate limit)**: aplicar backoff exponencial (ex.: 1s, 2s, 4s) antes de repetir.
- **timeout / 5xx**: tratar como transitorio; repetir com backoff.
- **Limite de repair loop**: no maximo 3 tentativas por operacao. Esgotado o limite, abortar e reportar o estado parcial no resumo final, sem mascarar a falha.

## Workspace

O workspace alvo e informado pelo utilizador (nome ou ID); se nao declarado, perguntar antes de operar. Todas as operacoes de collection e environment devem ser feitas nesse workspace.

## Regras obrigatorias

1. Usar sempre o workspace do Postman informado pelo utilizador.
2. A collection deve sempre ter o nome do repositorio atual.
3. Todo request deve ter ao menos um teste de status code.
4. Organizar requests por pastas (dominio/modulo/feature), evitando collection desorganizada.
5. Se a collection ja existir, atualizar testes existentes e adicionar novos conforme o pedido do utilizador.
6. Usar environment para valores mutaveis (ex.: URL, token, ids), sem hardcode.
7. Nome de environment padrao: `local <nome_repositorio>`.
8. Se o utilizador pedir ambiente de development, nomear como `dev <nome_repositorio>`.
9. Se o environment ja existir, atualizar/criar variaveis necessarias nele; se nao existir, criar.
10. Apos criar ou atualizar collection e environment, executar sincronizacao para garantir persistencia e consistencia no Postman.
11. Sempre que possivel, sincronizar por UID (PUT direto) para reduzir latencia e evitar drift.

## Contexto fixo para execucao agil

- Workspace alvo: o informado pelo utilizador (nome ou ID)
- Via padrao: tools `mcp__mcp-postman__*` (autenticacao gerida pelo MCP server).
- Fallback HTTP (somente quando MCP indisponivel):
  - API base: `https://api.getpostman.com`
  - Header: `Authorization: Bearer ${POSTMAN_API_KEY}`

Nunca colocar o valor literal de um token Postman nesta skill, em scripts versionados ou em logs. Usar exclusivamente a variavel de ambiente `${POSTMAN_API_KEY}`.

## Regra de seguranca para arquivos locais

Se por qualquer motivo for necessario criar arquivo local de script, configuracao ou log contendo chave Bearer/token do Postman:

1. Tratar esse arquivo como temporario.
2. Excluir o arquivo ao final da execucao, sem excecao.
3. Se precisar novamente em outra execucao, recriar o arquivo temporario.
4. Nunca manter esse arquivo no projeto local apos finalizar.
5. Nunca commitar arquivos contendo token/chave de acesso.

## Fluxo de execucao rapido

Executar via tools `mcp__mcp-postman__*`:

1. Identificar o nome do repositorio atual.
2. Resolver o workspace informado (`getWorkspaces`) e os UIDs da collection e do environment do repositorio (`getCollections` / `getEnvironments`).
   - Se UIDs existirem: usar `putCollection` / `putEnvironment` por UID.
   - Se nao existirem: criar (`createCollection` / `createEnvironment`) e guardar os UIDs retornados para as proximas execucoes.
3. Mapear endpoints solicitados e organizar em pastas por contexto funcional (`createCollectionFolder`).
4. Criar/atualizar requests com URL usando variaveis de environment (`createCollectionRequest` / `updateCollectionRequest`).
5. Garantir script de teste em todos os requests (minimo: status code).
6. `getCollection` para preservar `info._postman_id` e `info.uid` antes do `putCollection`.
7. `putCollection` por UID (substituicao completa e sincronizacao rapida).
8. `putEnvironment` por UID com variaveis atualizadas.
9. Validar sincronizacao (retorno 2xx das tools e resumo final). Aplicar o error mapping da estrategia padrao a qualquer falha.

## Sincronismo via fallback HTTP (script utilitario)

Usar apenas no fallback HTTP (MCP indisponivel). A skill inclui um script generico em `scripts/postman-sync.js`.

Sequenciar o sincronismo assim:

1. Ler payload da collection de arquivo JSON.
2. Fazer GET da collection atual para preservar metadados (`_postman_id` e `uid`).
3. Fazer PUT da collection por UID.
4. Fazer PUT do environment por UID.
5. Encerrar com logs objetivos listando pastas e variaveis sincronizadas.

Esse fluxo deterministico reduz decisoes em tempo de execucao com poucas chamadas.

Passar o token sempre pela variavel de ambiente `${POSTMAN_API_KEY}` (nunca o valor literal):

```bash
POSTMAN_API_KEY=${POSTMAN_API_KEY} node ~/.claude/plugins/local/scrapforge/skills/documentacao/expert-postman/scripts/postman-sync.js
```

Opcoes recomendadas:

```bash
POSTMAN_API_KEY=${POSTMAN_API_KEY} node ~/.claude/plugins/local/scrapforge/skills/documentacao/expert-postman/scripts/postman-sync.js \
  --repo-name <nome_repositorio> \
  --env-prefix local \
  --collection-file ./scripts/postman-collection.json
```

Exemplo para ambiente de development:

```bash
POSTMAN_API_KEY=${POSTMAN_API_KEY} node ~/.claude/plugins/local/scrapforge/skills/documentacao/expert-postman/scripts/postman-sync.js \
  --repo-name <nome_repositorio> \
  --env-prefix dev
```

## Estrutura recomendada da collection

- Pasta por contexto funcional (ex.: `Auth`, `Pacientes`, `Agendamentos`, `Relatorios`).
- Dentro de cada pasta, requests nomeados por acao e endpoint.
- Evitar requests sem pasta.

## Padrao de URL e autenticacao

- URL deve usar variavel de environment, por exemplo:
  - `{{baseUrl}}/v1/recurso`
- Token deve usar variavel de environment, por exemplo:
  - Header `Authorization: Bearer {{token}}`

## Variaveis de environment (minimo)

Definir e manter, no minimo:

- `baseUrl`
- `token`

Adicionar variaveis conforme necessidade dos testes:

- `patientId`
- `appointmentId`
- outras variaveis pedidas pelo utilizador

Sempre que o projeto exigir, adicionar variaveis de autenticacao e contexto (ex.: `apiKey`, `adminKey`, `partnerId`, `username`, `password`, `timestamp`, `document`, `email`).

## Script de teste minimo (obrigatorio)

Todo request deve conter pelo menos uma asercao de status code, com o valor esperado **proprio do request** (nao uma variavel unica de environment). Exemplo para um POST que cria recurso:

```javascript
pm.test("status code is 201", function () {
  pm.response.to.have.status(201);
});
```

Definir o status esperado conforme o contrato de cada endpoint (ex.: 200, 201, 204, 400, 401, 404). Requests distintos no mesmo fluxo tem status esperados distintos.

## Regras para atualizar projetos existentes

Quando ja existir projeto/collection no Postman:

1. Nao duplicar requests ja existentes.
2. Revisar scripts atuais e garantir que todos validam status code.
3. Reorganizar requests em pastas quando estiverem fora do padrao.
4. Preservar o que ja funciona e aplicar mudancas incrementais.
5. Adicionar novos requests e testes conforme novas solicitacoes do utilizador.
6. Priorizar operacoes idempotentes por UID para acelerar sincronismo.
7. Se houver conflito, manter a versao gerada mais recente da collection e registrar o impacto no resumo final.

## Convencao de environments

- Padrao: `local <nome_repositorio>`
- Development (quando solicitado): `dev <nome_repositorio>`

Se o utilizador pedir outro ambiente, seguir a mesma convencao `<prefixo> <nome_repositorio>` e confirmar o prefixo esperado quando houver ambiguidade.

## Fallback HTTP (quando MCP indisponivel)

Recorrer a API HTTP oficial (`https://api.getpostman.com` com `Authorization: Bearer ${POSTMAN_API_KEY}`) somente quando o MCP server `mcp-postman` estiver indisponivel ou uma operacao necessaria nao tiver tool MCP correspondente. Aplicar o mesmo padrao desta skill e o mesmo error mapping. Registrar no resumo final que o fallback foi usado e o motivo.

## Contrato de saida

Ao finalizar, reportar de forma objetiva os campos abaixo:

- Collection criada ou atualizada (nome do repositorio) e UID
- Pastas criadas/ajustadas
- Requests criados/atualizados
- Scripts de teste aplicados (status esperado por request)
- Environment criado/atualizado, UID e variaveis adicionadas/alteradas
- Via usada (`mcp` padrao ou `http` fallback) e, se fallback, o motivo
- Resultado da sincronizacao

### Schema de retorno

```json
{
  "collection": { "name": "string", "uid": "string", "action": "created|updated" },
  "folders": ["string"],
  "requests": [{ "name": "string", "expectedStatus": 0, "action": "created|updated" }],
  "environment": { "name": "string", "uid": "string", "variables": ["string"], "action": "created|updated" },
  "via": "mcp|http",
  "fallbackReason": "string|null",
  "sync": { "collection": "ok|failed", "environment": "ok|failed" }
}
```

### Criterio de done (observavel)

A execucao so e concluida quando:

1. `putCollection` (ou `createCollection`) retornou 2xx e a collection contem todas as pastas/requests solicitados.
2. `putEnvironment` (ou `createEnvironment`) retornou 2xx com as variaveis necessarias.
3. Todo request possui ao menos uma asercao de status code.
4. UIDs de collection e environment estao registrados no contrato de saida.

Falha em qualquer item apos o limite de repair loop encerra a execucao com estado parcial reportado, sem afirmar sucesso.
