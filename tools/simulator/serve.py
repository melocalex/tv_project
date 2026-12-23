#!/usr/bin/env python3
"""Servidor do simulador.

Duas tarefas:

1. Servir public/ com isolamento cross-origin. O brs-engine fala com o worker
   por SharedArrayBuffer, que o navegador so libera em pagina cross-origin
   isolated. COEP credentialless, e nao require-corp, para continuar podendo
   exibir tvg-logo de outro dominio, que e de onde vem todo logo de IPTV.

2. Encaminhar a API Xtream. No navegador, o roUrlTransfer do canal vira fetch,
   e o provedor nao manda cabecalho CORS: a chamada morreria. Aqui ela vai para
   /xt/<n>/..., que e mesma origem, e este servidor repassa para o host n.
   So os hosts listados em MELO_UPSTREAMS sao alcancaveis; qualquer outro
   caminho da 404. Nao e proxy aberto, e so escuta em 127.0.0.1.
   Com MELO_SIM_API_ONLY=1 so player_api.php passa: a previa de canal nao
   abre stream, e a conta de uma tela so continua livre para a TV.

3. Encaminhar Duas telas. /mvapi/* (POST start/stop) e /mv/* (o HLS montado)
   vao para o servidor de duas telas (MELO_MULTIVIEW, padrao
   http://127.0.0.1:8099), com o Host deste simulador: assim a URL que ele
   devolve aponta para ca e o video tambem e mesma origem.

Escutar so em 127.0.0.1 nao basta: um site aberto no navegador pode apontar
um dominio dele para 127.0.0.1 (DNS rebinding) e ler daqui o MeloPlayer.zip,
que leva o config/playlist.json com usuario e senha. Por isso todo pedido
precisa vir com Host 127.0.0.1:<porta> ou localhost:<porta>; o dominio do
atacante chega com o nome dele no Host e leva 403.
"""

import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "public")
PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8732
UPSTREAMS = json.loads(os.environ.get("MELO_UPSTREAMS", "[]"))
TIMEOUT_SECONDS = int(os.environ.get("MELO_PROXY_TIMEOUT", "30"))
API_ONLY = os.environ.get("MELO_SIM_API_ONLY", "") == "1"
# Paineis Xtream costumam recusar cliente sem User-Agent de player.
USER_AGENT = os.environ.get("MELO_PROXY_UA", "VLC/3.0.20 LibVLC/3.0.20")
MULTIVIEW = os.environ.get("MELO_MULTIVIEW", "http://127.0.0.1:8099").rstrip("/")
IMAGE_HOSTS = ("https://images-assets.nasa.gov/",)


class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=ROOT, **kwargs)

    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "credentialless")
        self.send_header("Cross-Origin-Resource-Policy", "same-origin")
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def host_ok(self):
        if self.headers.get("Host", "") in (f"127.0.0.1:{PORT}", f"localhost:{PORT}"):
            return True
        self.send_error(403, "Host nao e 127.0.0.1 nem localhost")
        return False

    def do_HEAD(self):
        if self.host_ok():
            super().do_HEAD()

    def do_GET(self):
        if not self.host_ok():
            return
        if self.path.startswith("/xt/"):
            self.forward()
        elif self.path.startswith("/mv/"):
            self.relay(MULTIVIEW + self.path, None)
        elif self.path.startswith("/img?u="):
            # Fotos da NASA: o servidor de imagens nao manda CORS e o navegador
            # recusa. So esse host passa; nao e proxy aberto.
            target = urllib.parse.unquote(self.path[len("/img?u="):])
            if not target.startswith(IMAGE_HOSTS):
                self.send_error(404, "host de imagem nao liberado")
                return
            self.relay(target, None, {"User-Agent": USER_AGENT})
        else:
            super().do_GET()

    def do_POST(self):
        if not self.host_ok():
            return
        if not self.path.startswith("/mvapi/"):
            self.send_error(404, "so /mvapi/ aceita POST")
            return
        length = int(self.headers.get("Content-Length", "0"))
        self.relay(MULTIVIEW + "/" + self.path[len("/mvapi/"):], self.rfile.read(length))

    def forward(self):
        # /xt/<indice>/<resto do caminho e query>
        rest = self.path[len("/xt/"):]
        index_text, _, tail = rest.partition("/")
        if not index_text.isdigit() or int(index_text) >= len(UPSTREAMS):
            self.send_error(404, "upstream desconhecido")
            return

        if API_ONLY and not tail.startswith("player_api.php"):
            self.send_error(403, "stream bloqueado no simulador (MELO_SIM_API_ONLY)")
            return

        target = UPSTREAMS[int(index_text)].rstrip("/") + "/" + tail
        self.relay(target, None, {"User-Agent": USER_AGENT})

    def relay(self, target, body, headers=None):
        # Para o servidor de duas telas vai o Host deste simulador (ele monta a
        # URL do video com ele) e nenhum Origin (ele recusa navegador).
        if headers is None:
            headers = {"Host": self.headers.get("Host", ""), "Content-Type": "application/json"}
        request = urllib.request.Request(target, data=body, headers=headers)
        try:
            with urllib.request.urlopen(request, timeout=TIMEOUT_SECONDS) as upstream:
                body = upstream.read()
                status = upstream.status
                content_type = upstream.headers.get("Content-Type", "application/octet-stream")
        except urllib.error.HTTPError as error:
            body = error.read()
            status = error.code
            content_type = error.headers.get("Content-Type", "text/plain")
        except Exception as error:  # rede caiu, timeout, DNS
            self.send_error(502, f"upstream falhou: {type(error).__name__}")
            return

        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    print(f"simulador em http://127.0.0.1:{PORT}/  ({len(UPSTREAMS)} upstream(s) liberado(s))")
    ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
