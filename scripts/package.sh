#!/usr/bin/env bash
# Empacota o canal LibreTV (sem credenciais ou segredos).
set -euo pipefail

cd "$(dirname "$0")/.."

OUT="dist/LibreTV.zip"
mkdir -p dist
rm -f "$OUT"

python3 tools/gen_images.py images >/dev/null

zip -q -r "$OUT" \
  manifest \
  source \
  components \
  images \
  content \
  playlists/demo.m3u \
  -x '*.DS_Store' '__MACOSX/*' 'config/playlist.json'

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
