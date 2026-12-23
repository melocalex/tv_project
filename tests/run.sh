#!/usr/bin/env bash
# Compila BrighterScript (.bs -> dist/staging & dist/test-staging) e roda testes unitarios (brs-cli).
set -euo pipefail

cd "$(dirname "$0")/.."

echo "=== 1. BrighterScript (checagem estatica + plugin libretv-guard) ==="
rm -rf dist/staging dist/test-staging
npx bsc --project bsconfig.json

if grep -qi "net\.brs" dist/staging/components/MainScene.xml; then
  echo "ERRO: Net.brs foi injetado em MainScene.xml!" >&2
  exit 1
fi

echo "=== 2. Compilando testes BrighterScript ==="
npx bsc --project bsconfig.test.json

echo "=== 3. Testes unitarios (brs-cli) ==="
out="$(npx -y -p brs-node@2.6.2 brs-cli \
  dist/test-staging/source/bslib.brs \
  dist/test-staging/source/Types.brs \
  dist/test-staging/source/Models.brs \
  dist/test-staging/source/Text.brs \
  dist/test-staging/source/Store.brs \
  dist/test-staging/source/M3U.brs \
  dist/test-staging/source/Xmltv.brs \
  dist/test-staging/source/Playback.brs \
  dist/test-staging/source/LocalSetup.brs \
  dist/test-staging/source/I18n.brs \
  dist/test-staging/source/test_core.brs 2>&1)"
echo "$out"
if echo "$out" | grep -q "FAIL:"; then
  exit 1
fi
if ! echo "$out" | grep -q "0 falhas"; then
  exit 1
fi
