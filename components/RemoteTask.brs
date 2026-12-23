' RemoteTask.brs
' Comunicacao leve entre a TV e o site mobile de controle remoto (Cloudflare
' Worker). Nenhuma credencial ou URL de reproducao sai da TV.

sub init()
    m.top.functionName = "runRemoteTask"
end sub

sub runRemoteTask()
    server = m.top.server
    code = m.top.code
    mode = m.top.mode
    if server = invalid or server = "" or code = invalid or code = ""
        m.top.status = "idle"
        return
    end if
    while server.Right(1) = "/"
        server = server.Left(server.Len() - 1)
    end while

    if mode = "session"
        postRemoteJson(server + "/api/session/" + code, m.top.bodyJson, 6)
        m.top.status = "sent"
        return
    else if mode = "results"
        postRemoteJson(server + "/api/results/" + code, m.top.bodyJson, 8)
        m.top.status = "sent"
        return
    end if

    res = fetchUrl(server + "/api/cmd/" + code, {}, 8)
    if res.code = 204 or res.code = 404
        m.top.status = "idle"
        return
    end if
    if res.code <> 200 or res.body = ""
        m.top.status = "error"
        return
    end if

    parsed = ParseJson(res.body)
    if parsed = invalid or type(parsed) <> "roAssociativeArray"
        m.top.status = "error"
        return
    end if
    m.top.payload = parsed
    m.top.status = "command"
end sub

function postRemoteJson(url as String, bodyStr as String, timeoutSeconds as Integer) as Integer
    port = CreateObject("roMessagePort")
    transfer = CreateObject("roUrlTransfer")
    transfer.SetMessagePort(port)
    transfer.SetUrl(url)
    transfer.SetRequest("POST")
    transfer.AddHeader("Content-Type", "application/json")
    transfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    transfer.InitClientCertificates()

    if not transfer.AsyncPostFromString(bodyStr) then return 0
    event = wait(timeoutSeconds * 1000, port)
    if event = invalid
        transfer.AsyncCancel()
        return -1
    end if
    if type(event) = "roUrlEvent" then return event.GetResponseCode()
    return 0
end function
