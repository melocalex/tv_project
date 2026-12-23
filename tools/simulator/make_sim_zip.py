#!/usr/bin/env python3
"""Gera a copia do pacote que roda no simulador.

Igual ao pacote da TV, com uma diferenca: o host de cada servidor Xtream do
config/playlist.json vira http://127.0.0.1:<porta>/xt/<n>, que o serve.py
repassa para o host real. Assim o canal fala com o provedor sem esbarrar em
CORS, e o zip que vai para a TV continua apontando direto para o provedor.

Uso: make_sim_zip.py <zip de origem> <zip de destino> <porta>
Imprime em stdout a lista JSON dos hosts reais, na ordem dos indices.
"""

import json
import os
import sys
import zipfile


def main():
    origin, destination, port = sys.argv[1], sys.argv[2], sys.argv[3]
    sim_config_path = os.environ.get("SIM_CONFIG_FILE", "").strip()
    upstreams = []
    has_config = False

    def rewrite_config(data):
        config = json.loads(data)
        for source in config.get("sources", []):
            if source.get("mode") == "xtream" and source.get("host"):
                upstreams.append(source["host"])
                source["host"] = f"http://127.0.0.1:{port}/xt/{len(upstreams) - 1}"
        # Clear personal LAN endpoints not supported in OpenSofa.
        config.pop("multiviewUrl", None)
        config.pop("curatorUrl", None)
        config["imageProxy"] = f"http://127.0.0.1:{port}/img?u="
        return json.dumps(config, ensure_ascii=False, indent=2).encode("utf-8")

    with zipfile.ZipFile(origin) as zin, zipfile.ZipFile(destination, "w", zipfile.ZIP_DEFLATED) as zout:
        for info in zin.infolist():
            data = zin.read(info.filename)
            if info.filename == "config/playlist.json":
                has_config = True
                data = rewrite_config(data)
            zout.writestr(info, data)
        # Optional local-only config injected solely into the gitignored simulator zip
        # so dist/OpenSofa.zip stays 100% clean of credentials.
        if not has_config and sim_config_path and os.path.isfile(sim_config_path):
            with open(sim_config_path, "rb") as f:
                zout.writestr("config/playlist.json", rewrite_config(f.read()))

    print(json.dumps(upstreams))


if __name__ == "__main__":
    main()
