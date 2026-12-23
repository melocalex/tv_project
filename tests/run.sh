#!/usr/bin/env bash
# Roda checagem estatica (brighterscript) + testes unitarios BrightScript (brs-cli).
set -euo pipefail

cd "$(dirname "$0")/.."

echo "=== 1. BrighterScript (checagem estatica) ==="
npx -y brighterscript@0.73.8 --root-dir . --create-package false --copy-to-staging false

echo "=== 2. Testes unitarios BrightScript (brs-cli) ==="
out="$(npx -y -p brs-node@2.6.2 brs-cli source/Store.brs source/M3U.brs source/Text.brs source/Xmltv.brs source/I18n.brs tests/test_core.brs 2>&1)"
echo "$out"
if echo "$out" | grep -q "FAIL:"; then
  exit 1
fi
if ! echo "$out" | grep -q "0 falhas"; then
  exit 1
fi
