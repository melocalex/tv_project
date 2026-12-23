#!/usr/bin/env bash
# Roda o MeloPlayer no Mac, sem TV, usando o brs-engine (simulador de Roku da
# comunidade) com a extensao SceneGraph.
#
#   ./scripts/simulator.sh          sobe e imprime a URL
#   PORT=9000 ./scripts/simulator.sh
#
# Limites conhecidos, para nao te enganar:
#  - SceneGraph no brs-engine e beta. O layout aproxima, nao e identico: o
#    ButtonGroup horizontal, por exemplo, desenha empilhado aqui.
#  - Requisicao de rede do canal passa pelo fetch do navegador, logo esbarra em
#    CORS. Lista remota normalmente NAO carrega aqui; a de pkg:/ carrega.
#  - Video HLS tem suporte limitado. Para provar que toca, use a TV.
set -euo pipefail

cd "$(dirname "$0")/.."
SIM="tools/simulator"
PORT="${PORT:-8732}"

command -v npm >/dev/null || { echo "npm nao encontrado" >&2; exit 1; }

mkdir -p "$SIM/public/lib"

if [ ! -d "$SIM/node_modules/brs-engine" ]; then
  echo "baixando brs-engine e a extensao SceneGraph..."
  ( cd "$SIM" && npm init -y >/dev/null 2>&1 || true
    npm i brs-engine@2.6.2 brs-scenegraph --no-audit --no-fund >/dev/null )
fi

cp "$SIM/node_modules/brs-engine/lib/brs.api.js" "$SIM/public/lib/"
cp "$SIM/node_modules/brs-engine/lib/brs.worker.js" "$SIM/public/lib/"
cp "$SIM/node_modules/brs-scenegraph/lib/brs-sg.js" "$SIM/public/lib/"

# O common.zip do brs-scenegraph tem as fontes de sistema que o do engine nao
# traz; com o do engine o canal morre em common:/fonts/system-fonts.json.
mkdir -p "$SIM/public/assets"
cp "$SIM/node_modules/brs-scenegraph/assets/common.zip" "$SIM/public/assets/common.zip"

cp "$SIM/index.html" "$SIM/public/index.html"

./scripts/package.sh >/dev/null

# Copia para o simulador com os hosts Xtream trocados pelo proxy local.
UPSTREAMS="$(python3 -I "$SIM/make_sim_zip.py" dist/LibreTV.zip "$SIM/public/MeloPlayer.zip" "$PORT")"

pkill -f "simulator/serve.py" 2>/dev/null || true
MELO_UPSTREAMS="$UPSTREAMS" python3 -I "$SIM/serve.py" "$PORT" &
sleep 1
echo
echo "abra:  http://127.0.0.1:$PORT/"
echo "Ctrl-C encerra."
wait
