' PairingTask.brs
' Consulta uma caixa temporaria (5 min TTL, leitura unica) para receber uma
' lista M3U ou conta Xtream colada pelo celular do usuario.

sub init()
    m.top.functionName = "pollOnce"
end sub

sub pollOnce()
    server = m.top.server
    code = m.top.code
    if server = invalid or server = "" or code = invalid or code = ""
        m.top.status = "idle"
        return
    end if
    while server.Right(1) = "/"
        server = server.Left(server.Len() - 1)
    end while

    res = fetchUrl(server + "/api/pair/" + code, {}, 10)
    if res.code = 204 or res.code = 404
        m.top.status = "waiting"
        return
    end if
    if res.code <> 200 or res.body = ""
        m.top.error = "HTTP " + res.code.ToStr()
        m.top.status = "error"
        return
    end if

    parsed = ParseJson(res.body)
    if parsed = invalid or type(parsed) <> "roAssociativeArray"
        m.top.error = "invalid json"
        m.top.status = "error"
        return
    end if

    m.top.payload = parsed
    m.top.status = "paired"
end sub
