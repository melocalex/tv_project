#!/usr/bin/env bash
# Compila BrighterScript e assina o canal Beta (SEM config/playlist.json, zero segredos).
#
#   ./scripts/package-beta.sh
#
# Requisitos: TV na tela inicial, senhas no Keychain (meloplayer-tv e meloplayer-pkg-key).
set -euo pipefail

cd "$(dirname "$0")/.."

ROKU_IP="${ROKU_IP:-192.168.1.50}"
BETA_ZIP="dist/OpenSofa-store.zip"
BETA_PKG="dist/OpenSofa-store.pkg"
STAGING="dist/staging"
BACKUP="$HOME/Library/Application Support/OpenSofa/OpenSofa-store.pkg"

active="$(curl -s -m 4 "http://$ROKU_IP:8060/query/active-app" || true)"
case "$active" in
  *'type="home"'*|*'id="dev"'*) ;;
  *) echo "TV em uso; abortei para nao interromper." >&2; exit 1 ;;
esac

mkdir -p dist "$(dirname "$BACKUP")"
rm -f "$BETA_ZIP" "$BETA_PKG"
rm -rf "$STAGING"

python3 tools/gen_images.py images >/dev/null
npx bsc --project bsconfig.json

if grep -qi "net\.brs" "$STAGING/components/MainScene.xml"; then
  echo "ERRO: Net.brs detectado em $STAGING/components/MainScene.xml!" >&2
  exit 1
fi

( cd "$STAGING" && zip -q -r "$OLDPWD/$BETA_ZIP" \
  manifest \
  source \
  components \
  images \
  content \
  playlists/demo.m3u \
  -x '*.DS_Store' '__MACOSX/*' 'config/playlist.json' )

zip_entries="$(unzip -Z1 "$BETA_ZIP")"
if printf '%s\n' "$zip_entries" | grep -qiE "playlist\.json|amostra\.m3u"; then
  echo "ERRO: arquivo privado vazou para o pacote beta!" >&2
  exit 1
fi
bad_playlists="$(printf '%s\n' "$zip_entries" | grep -E '^playlists/.+' | grep -v '^playlists/demo\.m3u$' || true)"
if [ -n "$bad_playlists" ]; then
  echo "ERRO: playlist nao permitida no pacote beta: $bad_playlists" >&2
  exit 1
fi

echo "1/4 enviando zip limpo (sem credenciais)..."
python3 ./scripts/roku-upload.py install "$ROKU_IP" "$BETA_ZIP"

echo "2/4 assinando .pkg na TV..."
python3 ./scripts/roku-upload.py package "$ROKU_IP" "OpenSofa/1.0.0" "$BETA_PKG"
cp "$BETA_PKG" "$BACKUP"

echo "3/4 devolvendo TV para a tela inicial..."
printf 'press h\n' | nc -w 1 "$ROKU_IP" 8080 >/dev/null 2>&1 || true

echo
echo "Pronto: $BETA_PKG ($(du -h "$BETA_PKG" | cut -f1))"
echo "Suba em https://developer.roku.com -> Manage My Apps."
