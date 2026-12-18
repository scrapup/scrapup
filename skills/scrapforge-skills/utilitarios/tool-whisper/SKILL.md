---
name: tool-whisper
description: Transcreve audio e video localmente via Whisper (OpenAI) em Docker. Use quando o utilizador pedir para transcrever audio, transcrever video, converter fala em texto, ouvir reuniao, extrair texto de gravacao, ou qualquer tarefa que envolva speech-to-text.
metadata:
  obsidian_identifier: scrapforge:tool-whisper
---

# Whisper — Transcricao Local

Transcrever audio e video localmente via Whisper ASR webservice em Docker. Aceita audio e video, retorna texto.

## Pre-condicao

Container `whisper` do compose `~/Develop/ia-integrations/docker-compose.yml`, profile `tools`.

Se `docker compose ... ps` falhar por daemon Docker indisponivel (nao por container parado), recuperar via skill `/scrapforge:enable-docker-server` antes de re-tentar.

## Verificar / subir

```bash
# Verificar se esta a correr
docker compose -f ~/Develop/ia-integrations/docker-compose.yml ps whisper

# Subir (primeira vez baixa modelo ~1.5 GB)
docker compose -f ~/Develop/ia-integrations/docker-compose.yml --profile tools up whisper -d
```

Aguardar health: `curl -s http://localhost:9000/health` deve retornar 200.

## Transcrever

```bash
# Texto simples
curl -s -F "audio_file=@<FICHEIRO>" -F "language=pt" "http://localhost:9000/asr?output=txt"

# Legendas SRT (com timestamps)
curl -s -F "audio_file=@<FICHEIRO>" -F "language=pt" "http://localhost:9000/asr?output=srt"

# Legendas VTT
curl -s -F "audio_file=@<FICHEIRO>" -F "language=pt" "http://localhost:9000/asr?output=vtt"

# JSON (com timestamps por segmento)
curl -s -F "audio_file=@<FICHEIRO>" -F "language=pt" "http://localhost:9000/asr?output=json"
```

Substituir `<FICHEIRO>` pelo caminho do audio/video. Formatos suportados: mp3, mp4, wav, flac, webm, m4a, ogg. O campo `audio_file` da API serve tambem para video — o servico extrai a faixa de audio do ficheiro.

Para idiomas diferentes de portugues: alterar `language=pt` (ex: `language=en`, `language=es`). Omitir para detecao automatica.

Formato de saida default quando o utilizador nao especifica:

| Pedido | Formato |
|---|---|
| Sem formato indicado | `txt` |
| Legendas | `srt` |
| Timestamps por trecho | `json` |

## Limites

| Parametro | Valor |
|---|---|
| Modelo | `turbo` (~6 GB RAM) |
| Limite memoria Docker | `8g` |
| Porta | `9000` |
| Ficheiros longos (>1h) | Funciona, mas leva minutos |

## Quando NAO usar

- Transcricao que exige diarizacao de falantes (quem disse o que) — Whisper nao separa locutores.
- Audio sob compliance que proiba processamento fora de pipeline auditado.

## Falha e fallback

- `curl http://localhost:9000/health` nao retorna 200 apos subir → daemon Docker pode estar offline; seguir `/scrapforge:enable-docker-server` antes de re-tentar.
- Formato fora da lista suportada → converter para wav/mp3 antes, ou reportar que o formato nao e aceite. Nao tentar transcrever.
- `/asr` retorna erro ou timeout → reportar o status HTTP ao utilizador. Nao afirmar transcricao concluida sem o corpo da resposta.

## Parar

```bash
docker compose -f ~/Develop/ia-integrations/docker-compose.yml stop whisper
```
