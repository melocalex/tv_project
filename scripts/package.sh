#!/usr/bin/env bash
# Compila BrighterScript (.bs -> .brs em dist/staging) e empacota o canal OpenSofa (sem credenciais).
set -euo pipefail

cd "$(dirname "$0")/.."

OUT="dist/OpenSofa.zip"
STAGING="dist/staging"
mkdir -p dist
rm -f "$OUT"
rm -rf "$STAGING"

python3 tools/gen_images.py images >/dev/null
npx bsc --project bsconfig.json

if grep -qi "net\.brs" "$STAGING/components/MainScene.xml"; then
  echo "ERRO: Net.brs detectado em $STAGING/components/MainScene.xml!" >&2
  exit 1
fi

( cd "$STAGING" && zip -q -r "$OLDPWD/$OUT" \
  manifest \
  source \
  components \
  images \
  content \
  playlists/demo.m3u \
  -x '*.DS_Store' '__MACOSX/*' 'config/playlist.json' )

zip_entries="$(unzip -Z1 "$OUT")"
if printf '%s\n' "$zip_entries" | grep -qiE "playlist\.json|amostra\.m3u"; then
  echo "ERRO: arquivo privado detectado no pacote publico!" >&2
  exit 1
fi
bad_playlists="$(printf '%s\n' "$zip_entries" | grep -E '^playlists/.+' | grep -v '^playlists/demo\.m3u$' || true)"
if [ -n "$bad_playlists" ]; then
  echo "ERRO: playlist nao permitida no pacote publico: $bad_playlists" >&2
  exit 1
fi

echo "$OUT  ($(du -h "$OUT" | cut -f1))"
unzip -l "$OUT" | tail -n 1
