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
import sys
import zipfile


def main():
    origin, destination, port = sys.argv[1], sys.argv[2], sys.argv[3]
    upstreams = []

    with zipfile.ZipFile(origin) as zin, zipfile.ZipFile(destination, "w", zipfile.ZIP_DEFLATED) as zout:
        for info in zin.infolist():
            data = zin.read(info.filename)
            if info.filename == "config/playlist.json":
                config = json.loads(data)
                for source in config.get("sources", []):
                    if source.get("mode") == "xtream" and source.get("host"):
                        upstreams.append(source["host"])
                        source["host"] = f"http://127.0.0.1:{port}/xt/{len(upstreams) - 1}"
                # Duas telas: o navegador nao fala direto com o servidor do
                # Mac (ele recusa pedido com Origin); o serve.py repassa.
                if config.get("multiviewUrl"):
                    config["multiviewUrl"] = f"http://127.0.0.1:{port}/mvapi"
                # Fotos da NASA: o servidor de imagens nao manda CORS.
                config["imageProxy"] = f"http://127.0.0.1:{port}/img?u="
                data = json.dumps(config, ensure_ascii=False, indent=2).encode("utf-8")
            zout.writestr(info, data)

    print(json.dumps(upstreams))


if __name__ == "__main__":
    main()
