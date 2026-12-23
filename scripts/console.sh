#!/usr/bin/env bash
# Console de depuracao do Roku: e aqui que aparecem os erros de BrightScript.
# Ctrl-C encerra.
set -euo pipefail
ROKU_IP="${ROKU_IP:-192.168.1.50}"
echo "conectando em $ROKU_IP:8085 (Ctrl-C sai)"
exec nc "$ROKU_IP" 8085
