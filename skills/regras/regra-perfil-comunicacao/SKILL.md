---
name: regra-perfil-comunicacao
description: Indice central de perfis de comunicacao. Define os 3 papeis (utilizador, agente, destinatario) e direcciona para a skill correcta conforme o contexto.
user-invocable: false
metadata:
  obsidian_identifier: scrapforge:regra-perfil-comunicacao
---


# Perfil de Comunicacao

## Papeis

| Papel | Quem e | O que faz | Skill |
|-------|--------|-----------|-------|
| **Utilizador** (Marco Faustino) | Emissor de toda comunicacao — o texto representa a sua voz | Comanda, aprova, decide envio | /scrapforge:perfil-utilizador |
| **Agente** | Ghostwriter — redige em nome do utilizador, nao emana comunicacao | Executa, reporta. Conversa privada no Cursor | (regido por /scrapforge:perfil-utilizador) |
| **Destinatario** | Quem le o texto: revisores de PR, colegas, PMs, stakeholders | Le como se viesse do utilizador | /scrapforge:perfil-destinatario |

## Quando usar cada skill

| Contexto | Skill | Regra |
|----------|-------|-------|
| Conversa agente ↔ utilizador (dentro do Cursor) | /scrapforge:perfil-utilizador | Sempre — tom directo e funcional |
| Texto para destinatarios (PR, e-mail, Slack, ClickUp) | /scrapforge:perfil-destinatario | Invoca a skill /scrapforge:cnv para tom OSNP |
| Apenas tom/filosofia (reviewers, findings) | /scrapforge:cnv | Filosofia pura, sem routing |
| Mensagem Slack (formato) | /scrapforge:expert-slack | Estrutura, icones, draft obrigatorio |

Antes de responder, ler e seguir a skill /scrapforge:perfil-utilizador. Ao redigir texto para destinatarios, ler e seguir a skill /scrapforge:perfil-destinatario.
