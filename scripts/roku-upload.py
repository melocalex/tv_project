#!/usr/bin/env python3
"""Envio HTTP Digest em duas etapas para a Roku TV (sem Broken Pipe no OS 16).

O curl --digest -F envia o zip inteiro ja na primeira tentativa sem senha; a
Roku 16.0.4 devolve 401 e fecha o socket no meio (curl 55: Broken pipe).
Aqui fazemos um GET vazio primeiro para obter o nonce e so entao mandamos o
POST autenticado uma unica vez.
"""

import hashlib
import http.client
import os
import re
import socket
import subprocess
import sys
import time
import uuid


def keychain_get(service, account="rokudev"):
    try:
        return subprocess.check_output(
            ["security", "find-generic-password", "-s", service, "-a", account, "-w"],
            text=True,
            stderr=subprocess.DEVNULL,
        ).strip()
    except subprocess.CalledProcessError:
        return ""


def digest_header(method, uri, user, password, www_auth):
    def param(name):
        m = re.search(rf'{name}="([^"]+)"', www_auth)
        if m:
            return m.group(1)
        m = re.search(rf"{name}=([^,\s]+)", www_auth)
        return m.group(1) if m else ""

    realm = param("realm")
    nonce = param("nonce")
    qop = param("qop")
    nc = "00000001"
    cnonce = uuid.uuid4().hex[:16]
    ha1 = hashlib.md5(f"{user}:{realm}:{password}".encode()).hexdigest()
    ha2 = hashlib.md5(f"{method}:{uri}".encode()).hexdigest()
    if qop:
        qop_val = "auth" if "auth" in qop else qop.split(",")[0]
        resp = hashlib.md5(f"{ha1}:{nonce}:{nc}:{cnonce}:{qop_val}:{ha2}".encode()).hexdigest()
        return (
            f'Digest username="{user}", realm="{realm}", nonce="{nonce}", '
            f'uri="{uri}", qop={qop_val}, nc={nc}, cnonce="{cnonce}", response="{resp}"'
        )
    resp = hashlib.md5(f"{ha1}:{nonce}:{ha2}".encode()).hexdigest()
    return f'Digest username="{user}", realm="{realm}", nonce="{nonce}", uri="{uri}", response="{resp}"'


def roku_request(ip, method, path, password, fields=None, files=None, timeout=30):
    conn = http.client.HTTPConnection(ip, 80, timeout=15)
    conn.request("GET", path)
    r0 = conn.getresponse()
    r0.read()
    www_auth = r0.getheader("WWW-Authenticate", "")
    conn.close()
    if not www_auth:
        raise RuntimeError(f"Roku nao enviou desafio Digest em {path} (HTTP {r0.status})")

    headers = {
        "Authorization": digest_header(method, path, "rokudev", password, www_auth),
        "Connection": "close",
    }
    body = b""
    if method == "POST":
        boundary = "----MeloUpload" + uuid.uuid4().hex
        parts = []
        for k, v in (fields or {}).items():
            parts.append(
                f'--{boundary}\r\nContent-Disposition: form-data; name="{k}"\r\n\r\n{v}\r\n'.encode()
            )
        for k, (fname, fbytes) in (files or {}).items():
            parts.append(
                f'--{boundary}\r\nContent-Disposition: form-data; name="{k}"; filename="{fname}"\r\n'
                f"Content-Type: application/octet-stream\r\n\r\n".encode()
                + fbytes
                + b"\r\n"
            )
        parts.append(f"--{boundary}--\r\n".encode())
        body = b"".join(parts)
        headers["Content-Type"] = f"multipart/form-data; boundary={boundary}"
        headers["Content-Length"] = str(len(body))

    conn = http.client.HTTPConnection(ip, 80, timeout=timeout)
    conn.request(method, path, body=body, headers=headers)
    r = conn.getresponse()
    data = r.read()
    conn.close()
    return r.status, data


def cmd_install(ip, zip_path):
    pw = os.environ.get("ROKU_DEV_PASSWORD") or keychain_get("meloplayer-tv")
    if not pw:
        print("senha do Modo Desenvolvedor ausente", file=sys.stderr)
        sys.exit(1)
    with open(zip_path, "rb") as f:
        zbytes = f.read()
    st, data = roku_request(
        ip,
        "POST",
        "/plugin_install",
        pw,
        fields={"mysubmit": "Install", "passwd": ""},
        files={"archive": (os.path.basename(zip_path), zbytes)},
    )
    html = data.decode("utf-8", errors="ignore")
    if re.search(r"Install Success|Identical to previous", html, re.I):
        print(f"instalado em {ip}")
        return
    m_err = re.search(r'<font color="red">([^<]+)', html, re.I)
    msg = m_err.group(1).strip() if m_err else f"HTTP {st}"
    print(f"falhou ({msg})", file=sys.stderr)
    sys.exit(1)


def ensure_signing_key(ip, dev_pw):
    st, data = roku_request(ip, "GET", "/plugin_package", dev_pw)
    html = data.decode("utf-8", errors="ignore")
    if '"dev_key":true' in html:
        pkg_pw = os.environ.get("ROKU_PKG_PASSWORD") or keychain_get("meloplayer-pkg-key")
        if pkg_pw:
            return pkg_pw
        print("TV ja tem chave de assinatura, mas senha nao esta no Keychain (meloplayer-pkg-key)", file=sys.stderr)
        sys.exit(1)

    s = socket.create_connection((ip, 8080), timeout=30)
    s.settimeout(2)
    try:
        s.recv(4096)
    except socket.timeout:
        pass
    s.sendall(b"genkey\n")
    buf = ""
    deadline = time.time() + 30
    while time.time() < deadline:
        try:
            chunk = s.recv(4096).decode("utf-8", errors="ignore")
            if chunk:
                buf += chunk
                if "Password:" in buf and "DevID:" in buf:
                    break
        except socket.timeout:
            if "Password:" in buf and "DevID:" in buf:
                break
    s.close()
    m_pw = re.search(r"Password:\s*(\S+)", buf)
    m_id = re.search(r"DevID:\s*(\S+)", buf)
    if not (m_pw and m_id):
        print("genkey nao devolveu Password/DevID", file=sys.stderr)
        sys.exit(1)
    pkg_pw = m_pw.group(1)
    subprocess.check_call(
        ["security", "add-generic-password", "-U", "-s", "meloplayer-pkg-key", "-a", "rokudev", "-w", pkg_pw]
    )
    print(f"chave criada (DevID: {m_id.group(1)}, senha salva no Keychain)")
    return pkg_pw


def cmd_package(ip, app_name, out_pkg):
    dev_pw = os.environ.get("ROKU_DEV_PASSWORD") or keychain_get("meloplayer-tv")
    if not dev_pw:
        print("senha do Modo Desenvolvedor ausente", file=sys.stderr)
        sys.exit(1)
    pkg_pw = ensure_signing_key(ip, dev_pw)
    st, data = roku_request(
        ip,
        "POST",
        "/plugin_package",
        dev_pw,
        fields={
            "mysubmit": "Package",
            "app_name": app_name,
            "passwd": pkg_pw,
            "pkg_time": str(int(time.time() * 1000)),
        },
    )
    html = data.decode("utf-8", errors="ignore")
    m_path = re.search(r'"pkgPath":"([^"]+\.pkg)"', html) or re.search(r'href="(pkgs/[^"]+\.pkg)"', html)
    if not m_path:
        msgs = re.findall(r'"messages":(\[[^\]]*\])', html)
        print(f"empacotamento falhou (HTTP {st}): {msgs}", file=sys.stderr)
        sys.exit(1)
    rel = "/" + m_path.group(1).lstrip("/")
    st2, pkg_bytes = roku_request(ip, "GET", rel, dev_pw)
    if st2 != 200 or len(pkg_bytes) < 10000:
        print(f"download do .pkg falhou (HTTP {st2})", file=sys.stderr)
        sys.exit(1)
    with open(out_pkg, "wb") as f:
        f.write(pkg_bytes)
    print(f"pacote assinado salvo em {out_pkg} ({len(pkg_bytes)} bytes)")


if __name__ == "__main__":
    if len(sys.argv) >= 4 and sys.argv[1] == "install":
        cmd_install(sys.argv[2], sys.argv[3])
    elif len(sys.argv) >= 5 and sys.argv[1] == "package":
        cmd_package(sys.argv[2], sys.argv[3], sys.argv[4])
    else:
        print("uso: roku-upload.py install <ip> <zip> | package <ip> <app_name> <out.pkg>", file=sys.stderr)
        sys.exit(2)
