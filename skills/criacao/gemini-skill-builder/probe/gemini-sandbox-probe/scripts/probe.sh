#!/usr/bin/env bash
# Sonda o ambiente Bash do Gemini Enterprise. Saída: linhas chave=valor.
echo "bash_version=${BASH_VERSION:-AUSENTE}"
echo "uname=$(uname -a 2>&1)"
echo "whoami=$(whoami 2>&1)"
echo "pwd=$(pwd)"
echo "script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for b in curl wget jq git zip unzip python3 pip3; do
  printf '%s=%s\n' "$b" "$(command -v "$b" || echo AUSENTE)"
done
