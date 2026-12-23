#!/usr/bin/env bash
# Sideload do canal na TV e abertura do canal de desenvolvimento.
#
#   ./scripts/install.sh          (senha do Keychain; sem ela, pergunta)
#   MELO_ABRIR=0 ./scripts/install.sh   instala sem abrir o canal
#
# A senha e a que a TV pediu ao ligar o Modo Desenvolvedor, nao a da conta Roku.
# Fica no Keychain do Mac (./scripts/vigia-tv.sh senha), nunca em arquivo.
#
# Cada instalacao guarda o zip em ~/Library/Application Support/OpenSofa:
# e ele que o vigia (scripts/vigia-tv.sh) reinstala quando a TV perde o canal.
set -euo pipefail

cd "$(dirname "$0")/.."

ROKU_IP="${ROKU_IP:-192.168.1.50}"
ZIP="${ZIP:-dist/OpenSofa.zip}"
GUARDADO="$HOME/Library/Application Support/OpenSofa/OpenSofa.zip"

if [ -z "${ROKU_DEV_PASSWORD:-}" ]; then
  ROKU_DEV_PASSWORD="$(security find-generic-password -s meloplayer-tv -a rokudev -w 2>/dev/null || true)"
fi
if [ -z "${ROKU_DEV_PASSWORD:-}" ]; then
  # Pergunta em vez de exigir na linha de comando: senha passada inline fica
  # no historico do shell.
  read -r -s -p "senha do Modo Desenvolvedor da TV: " ROKU_DEV_PASSWORD
  echo
fi

if [ -z "$ROKU_DEV_PASSWORD" ]; then
  echo "senha vazia" >&2
  exit 1
fi

[ -f "$ZIP" ] || ./scripts/package.sh

ROKU_DEV_PASSWORD="$ROKU_DEV_PASSWORD" python3 ./scripts/roku-upload.py install "$ROKU_IP" "$ZIP"

# O que foi para a TV fica guardado: o vigia reinstala exatamente isto, e nao
# o que estiver em dist/ (pode ser de outro branch). Junto, a versao do
# sistema da TV: quando ela mudar, o vigia sabe que a Roku atualizou.
mkdir -p "$(dirname "$GUARDADO")"
if [ "$ZIP" != "$GUARDADO" ]; then
  cp "$ZIP" "$GUARDADO"
fi
info="$(curl -s -m 8 "http://$ROKU_IP:8060/query/device-info" || true)"
versao="$(printf '%s' "$info" | sed -n 's:.*<software-version>\(.*\)</software-version>.*:\1:p' | head -n 1)"
build="$(printf '%s' "$info" | sed -n 's:.*<software-build>\(.*\)</software-build>.*:\1:p' | head -n 1)"
if [ -n "$versao" ]; then
  echo "$versao.$build" > "$(dirname "$GUARDADO")/versao-da-tv"
fi

if [ "${MELO_ABRIR:-1}" = 1 ]; then
  curl -s -d '' "http://$ROKU_IP:8060/launch/dev" >/dev/null
  echo "canal aberto na TV"
fi
