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
  playlists \
  -x '*.DS_Store' '__MACOSX/*' 'playlists/amostra.m3u'

if unzip -l "$OUT" | grep -q "playlist.json"; then
  echo "ERRO: playlist.json nao deve entrar no pacote publico!" >&2
  exit 1
fi

echo "$OUT  ($(du -h "$OUT" | cut -f1))"
unzip -l "$OUT" | tail -n 1
